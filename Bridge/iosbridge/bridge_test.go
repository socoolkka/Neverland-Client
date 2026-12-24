package bridge

import "testing"

func TestNormalizeUpstreamAcceptsHTTPBaseURL(t *testing.T) {
	got, err := normalizeUpstream("https://example.invalid:19132")
	if err != nil {
		t.Fatal(err)
	}
	if got != "https://example.invalid:19132" {
		t.Fatalf("unexpected normalized URL: %q", got)
	}
}

func TestNormalizeUpstreamRemovesJoinPath(t *testing.T) {
	got, err := normalizeUpstream("https://example.invalid:19132/v1/join")
	if err != nil {
		t.Fatal(err)
	}
	if got != "https://example.invalid:19132" {
		t.Fatalf("unexpected normalized URL: %q", got)
	}
}

func TestNormalizeUpstreamRejectsUnsupportedSchemes(t *testing.T) {
	for _, input := range []string{"ftp://example.invalid", "file:///tmp/server", "example.invalid:19132"} {
		if _, err := normalizeUpstream(input); err == nil {
			t.Fatalf("expected %q to be rejected", input)
		}
	}
}

func TestNormalizeUpstreamRejectsArbitraryPaths(t *testing.T) {
	if _, err := normalizeUpstream("https://example.invalid/private/path"); err == nil {
		t.Fatal("expected arbitrary path to be rejected")
	}
}

func TestNormalizeUpstreamAddsDefaultHTTPSPort(t *testing.T) {
	got, err := normalizeUpstream("https://example.invalid")
	if err != nil {
		t.Fatal(err)
	}
	if got != "https://example.invalid:443" {
		t.Fatalf("unexpected normalized URL: %q", got)
	}
}

func TestNormalizeUpstreamAddsDefaultHTTPPort(t *testing.T) {
	got, err := normalizeUpstream("http://example.invalid")
	if err != nil {
		t.Fatal(err)
	}
	if got != "http://example.invalid:80" {
		t.Fatalf("unexpected normalized URL: %q", got)
	}
}
