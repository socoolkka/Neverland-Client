# ICE connectivity check

The client now creates an ICE Binding Request with USERNAME, PRIORITY, the ICE role/tie-breaker attribute, optional USE-CANDIDATE, MESSAGE-INTEGRITY (HMAC-SHA1), and FINGERPRINT (CRC-32 XOR 0x5354554e). It sends the request to a remote UDP candidate and validates the transaction ID, Binding Success Response, MESSAGE-INTEGRITY, and FINGERPRINT.

Example:

```swift
try await ICEConnectivityCheckClient.check(
    remoteHost: remote.address,
    remotePort: remote.port,
    username: "\(remoteUfrag):\(localUfrag)",
    password: remoteIcePassword,
    localPriority: local.priority,
    role: .controlling,
    tieBreaker: localTieBreaker
)
```

Important limitations:
- The supplied remote candidate must be reachable and the peer must have matching ICE credentials.
- This implementation sends one check from the system-selected local UDP endpoint; it does not bind to a particular local candidate socket.
- It does not yet implement retransmission schedules, triggered checks, peer-reflexive candidate creation, role-conflict resolution, nomination orchestration, consent freshness, TURN, or a full ICE agent.
- A successful check proves this UDP check transaction succeeded; it does not establish DTLS/SCTP or a Bedrock data path.
