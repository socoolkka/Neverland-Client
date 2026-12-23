# STUN connectivity check

NeverlandCore includes an RFC 5389 Binding codec and a UDP client.

Example from an async context:

```swift
let result = try await STUNBindingClient.query(host: "stun.l.google.com", port: 19302)
if let mapped = result.xorMappedIPv4 {
    print("Mapped endpoint: \(mapped.address):\(mapped.port)")
}
```

The client validates the STUN transaction ID and accepts only a Binding Success Response. It uses a bounded timeout and cancels the UDP connection on completion.

This is a server-reflexive address discovery primitive only. It does not implement ICE candidate-pair checks, TURN relay allocation, DTLS, SCTP, or a Bedrock packet tunnel. A successful STUN response does not prove that two peers can establish a direct connection.
