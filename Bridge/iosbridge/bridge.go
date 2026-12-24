package bridge

import (
	"archive/zip"
	"bytes"
	"context"
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"io"
	"net"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"

	"github.com/df-mc/go-nethernet"
	"github.com/df-mc/go-nethernet/discovery"
	"github.com/df-mc/go-nethernet/endpoint"
	"github.com/sandertv/gophertunnel/minecraft"
	"github.com/sandertv/gophertunnel/minecraft/resource"
)

type bridgeRuntime struct {
	cancel     context.CancelFunc
	listener   *minecraft.Listener
	discovery  *discovery.Listener
	serverData *discovery.ServerData
	upstream   string
	players    atomic.Int32
	packIDs    map[string]struct{}
}

var (
	stateMu sync.Mutex
	current *bridgeRuntime
	lastErr string
)

const (
	gameVersion = "1.26.71"
	protocolID  = 2259
)

// Start starts a LAN NetherNet proxy on this iPhone. Incoming Switch sessions
// are authenticated and decoded by gophertunnel, then forwarded to the
// configured upstream Bedrock server over NetherNet.
func Start(upstreamURL, serverName, levelName, version string, protocolVersion, players, maxPlayers, gameType int32) string {
	stateMu.Lock()
	defer stateMu.Unlock()

	if current != nil {
		return "running"
	}

	normalized, err := normalizeUpstream(upstreamURL)
	if err != nil {
		lastErr = err.Error()
		return "error: " + lastErr
	}

	var networkIDBytes [8]byte
	if _, err = rand.Read(networkIDBytes[:]); err != nil {
		lastErr = err.Error()
		return "error: " + lastErr
	}
	networkID := uint64(0)
	for _, b := range networkIDBytes {
		networkID = (networkID << 8) | uint64(b)
	}
	if networkID == 0 {
		networkID = 1
	}

	nonceBytes := make([]byte, 16)
	if _, err = rand.Read(nonceBytes); err != nil {
		lastErr = err.Error()
		return "error: " + lastErr
	}

	discoveryListener, err := (discovery.ListenConfig{
		NetworkID:       networkID,
		DisableRequests: true,
	}).Listen(":7551")
	if err != nil {
		lastErr = fmt.Sprintf("LAN discovery could not bind UDP 7551: %v", err)
		return "error: " + lastErr
	}

	if serverName == "" {
		serverName = "Neverland"
	}
	if levelName == "" {
		levelName = "Neverland Bridge"
	}
	if version == "" {
		version = gameVersion
	}
	if protocolVersion != protocolID {
		_ = discoveryListener.Close()
		lastErr = fmt.Sprintf("upstream protocol %d is incompatible; this build requires %d (Bedrock 1.26.71)", protocolVersion, protocolID)
		return "error: " + lastErr
	}
	if maxPlayers <= 0 {
		maxPlayers = 10
	}
	if gameType < 0 || gameType > 2 {
		gameType = discovery.GameTypeSurvival
	}

	serverData := &discovery.ServerData{
		ServerName:            serverName,
		Protocol:              protocolVersion,
		Version:               version,
		LevelName:             levelName,
		GameType:              gameType,
		PlayerCount:           players,
		MaxPlayerCount:        maxPlayers,
		AcceptsOnlineAuth:     true,
		AcceptsSelfSignedAuth: false,
		Nonce:                 hex.EncodeToString(nonceBytes),
		ConnectionType:        4,
	}
	discoveryListener.ServerData(serverData)

	ctx, cancel := context.WithCancel(context.Background())
	network := minecraft.NetherNet{Signaling: discoveryListener}
	gameListener, err := (minecraft.ListenConfig{}).ListenNetwork(network, strconv.FormatUint(networkID, 10))
	if err != nil {
		cancel()
		_ = discoveryListener.Close()
		lastErr = fmt.Sprintf("NetherNet listener could not start: %v", err)
		return "error: " + lastErr
	}

	runtime := &bridgeRuntime{
		cancel:     cancel,
		listener:   gameListener,
		discovery:  discoveryListener,
		serverData: serverData,
		upstream:   normalized,
		packIDs:    make(map[string]struct{}),
	}
	current = runtime
	lastErr = ""
	go acceptLoop(ctx, runtime)
	return "running"
}

// Stop closes the LAN discovery socket and every active NetherNet session.
func Stop() {
	stateMu.Lock()
	runtime := current
	current = nil
	stateMu.Unlock()

	if runtime == nil {
		return
	}
	runtime.cancel()
	_ = runtime.listener.Close()
	_ = runtime.discovery.Close()
}

// Status returns a stable status string suitable for the SwiftUI status screen.
func Status() string {
	stateMu.Lock()
	defer stateMu.Unlock()
	if current != nil {
		return "advertising"
	}
	if lastErr != "" {
		return "error: " + lastErr
	}
	return "stopped"
}

// PlayerCount returns the number of accepted Switch sessions.
func PlayerCount() int32 {
	stateMu.Lock()
	runtime := current
	stateMu.Unlock()
	if runtime == nil {
		return 0
	}
	return runtime.players.Load()
}

func LastError() string {
	stateMu.Lock()
	defer stateMu.Unlock()
	return lastErr
}

const maxResourcePackArchiveSize = 128 << 20

func AddResourcePack(path string) string {
	packs, err := readResourcePacks(path)
	if err != nil {
		return "error: " + err.Error()
	}
	if len(packs) == 0 {
		return "error: no resource packs found in archive"
	}
	stateMu.Lock()
	defer stateMu.Unlock()
	if current == nil {
		return "error: start the LAN bridge before adding resource packs"
	}
	added := 0
	for _, pack := range packs {
		id := pack.UUID().String()
		current.listener.RemoveResourcePack(id)
		current.listener.AddResourcePack(pack)
		current.packIDs[id] = struct{}{}
		added++
	}
	return fmt.Sprintf("added %d resource pack(s)", added)
}

func RemoveResourcePack(id string) string {
	stateMu.Lock()
	defer stateMu.Unlock()
	if current == nil {
		return "error: LAN bridge is not running"
	}
	current.listener.RemoveResourcePack(id)
	delete(current.packIDs, id)
	return "removed"
}

func readResourcePacks(path string) ([]*resource.Pack, error) {
	if strings.ToLower(filepath.Ext(path)) != ".mcaddon" {
		info, err := os.Stat(path)
		if err != nil {
			return nil, fmt.Errorf("stat resource pack: %w", err)
		}
		if info.Size() > maxResourcePackArchiveSize {
			return nil, fmt.Errorf("resource pack exceeds the 128 MiB limit")
		}
		pack, err := resource.ReadPath(path)
		if err != nil {
			return nil, fmt.Errorf("read resource pack: %w", err)
		}
		return []*resource.Pack{pack}, nil
	}
	archive, err := zip.OpenReader(path)
	if err != nil {
		return nil, fmt.Errorf("open mcaddon archive: %w", err)
	}
	defer archive.Close()
	var packs []*resource.Pack
	for _, file := range archive.File {
		if !strings.EqualFold(filepath.Ext(file.Name), ".mcpack") {
			continue
		}
		if file.UncompressedSize64 > maxResourcePackArchiveSize {
			return nil, fmt.Errorf("resource pack %q exceeds the 128 MiB limit", filepath.Base(file.Name))
		}
		reader, err := file.Open()
		if err != nil {
			return nil, fmt.Errorf("open nested pack %q: %w", filepath.Base(file.Name), err)
		}
		data, readErr := io.ReadAll(io.LimitReader(reader, maxResourcePackArchiveSize+1))
		closeErr := reader.Close()
		if readErr != nil {
			return nil, fmt.Errorf("read nested pack %q: %w", filepath.Base(file.Name), readErr)
		}
		if closeErr != nil {
			return nil, fmt.Errorf("close nested pack %q: %w", filepath.Base(file.Name), closeErr)
		}
		if len(data) > maxResourcePackArchiveSize {
			return nil, fmt.Errorf("resource pack %q exceeds the 128 MiB limit", filepath.Base(file.Name))
		}
		pack, err := resource.Read(bytes.NewReader(data))
		if err != nil {
			return nil, fmt.Errorf("parse nested pack %q: %w", filepath.Base(file.Name), err)
		}
		packs = append(packs, pack)
	}
	return packs, nil
}
func normalizeUpstream(raw string) (string, error) {
	raw = strings.TrimSpace(raw)
	u, err := url.Parse(raw)
	if err != nil || u.Host == "" {
		return "", errors.New("enter a valid upstream server URL")
	}
	if u.Scheme != "http" && u.Scheme != "https" {
		return "", errors.New("upstream URL must use HTTP or HTTPS")
	}
	if u.User != nil || u.RawQuery != "" || u.Fragment != "" {
		return "", errors.New("upstream URL cannot contain credentials, query parameters, or fragments")
	}
	if u.Path != "" && u.Path != "/" && u.Path != "/v1/join" {
		return "", errors.New("upstream URL must be the server base URL")
	}
	u.Path = ""
	u.RawPath = ""
	if u.Port() == "" {
		port := "443"
		if u.Scheme == "http" {
			port = "80"
		}
		u.Host = net.JoinHostPort(u.Hostname(), port)
	}
	return strings.TrimRight(u.String(), "/"), nil
}

func acceptLoop(ctx context.Context, runtime *bridgeRuntime) {
	for {
		rawConn, err := runtime.listener.Accept()
		if err != nil {
			if ctx.Err() != nil {
				return
			}
			stateMu.Lock()
			if current == runtime {
				current = nil
			}
			lastErr = fmt.Sprintf("NetherNet accept failed: %v", err)
			stateMu.Unlock()
			runtime.cancel()
			_ = runtime.discovery.Close()
			return
		}
		clientConn, ok := rawConn.(*minecraft.Conn)
		if !ok {
			_ = rawConn.Close()
			continue
		}
		runtime.players.Add(1)
		updateAdvertisedPlayerCount(runtime)
		go proxySession(ctx, runtime, clientConn)
	}
}

func proxySession(ctx context.Context, runtime *bridgeRuntime, client *minecraft.Conn) {
	defer func() {
		runtime.players.Add(-1)
		updateAdvertisedPlayerCount(runtime)
	}()
	defer client.Close()

	upstreamClient := (endpoint.ClientConfig{
		Credentials: func(context.Context) (*nethernet.Credentials, error) {
			return &nethernet.Credentials{
				ICEServers: []nethernet.ICEServer{{
					URLs: []string{"stun:stun.l.google.com:19302"},
				}},
			}, nil
		},
	}).New()
	sessionCtx, cancel := context.WithCancel(ctx)
	stopClientCancel := context.AfterFunc(client.Context(), cancel)
	defer func() {
		stopClientCancel()
		cancel()
	}()
	dialer := minecraft.Dialer{ClientData: client.ClientData(), IdentityData: client.IdentityData(), KeepXBLIdentityData: true}
	server, err := dialer.DialContextNetwork(
		sessionCtx,
		minecraft.NetherNet{Signaling: upstreamClient},
		runtime.upstream,
	)
	if err != nil {
		stateMu.Lock()
		lastErr = fmt.Sprintf("Upstream connection failed: %v", err)
		stateMu.Unlock()
		_ = runtime.listener.Disconnect(client, "Upstream connection failed")
		return
	}
	defer server.Close()

	spawnErrors := make(chan error, 2)
	go func() { spawnErrors <- client.StartGameContext(sessionCtx, server.GameData()) }()
	go func() { spawnErrors <- server.DoSpawnContext(sessionCtx) }()
	for i := 0; i < 2; i++ {
		if err := <-spawnErrors; err != nil {
			_ = runtime.listener.Disconnect(client, "Could not start upstream world")
			return
		}
	}

	done := make(chan struct{}, 2)
	go relayPackets(client, server, done)
	go relayPackets(server, client, done)

	select {
	case <-ctx.Done():
	case <-client.Context().Done():
	case <-server.Context().Done():
	case <-done:
	}
	_ = client.Close()
	_ = server.Close()
}

func relayPackets(source, destination *minecraft.Conn, done chan<- struct{}) {
	for {
		packet, err := source.ReadPacket()
		if err != nil {
			done <- struct{}{}
			return
		}
		if err = destination.WritePacket(packet); err != nil {
			done <- struct{}{}
			return
		}
	}
}

func updateAdvertisedPlayerCount(runtime *bridgeRuntime) {
	data := *runtime.serverData
	data.PlayerCount = runtime.players.Load()
	runtime.discovery.ServerData(&data)
}
