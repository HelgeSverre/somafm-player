import Foundation
import Network
import Testing
@testable import SomaFM

/// Reproduce an Icecast stream with a gap longer than its initial burst.
/// Keep the server on loopback and use silent MP3 frames, so this test works offline.
@MainActor
@Test func waitsForPlayableAudio() async throws {
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    let listener = try NWListener(using: parameters)
    defer { listener.cancel() }
    listener.newConnectionHandler = { connection in
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { _, _, _, _ in
            let headers = Data("HTTP/1.1 200 OK\r\nContent-Type: audio/mpeg\r\nicy-br: 128\r\nConnection: close\r\n\r\n".utf8)
            // MPEG-1 Layer III, 128 kbps at 44.1 kHz, 1152 samples per frame.
            let frame = [UInt8](arrayLiteral: 0xff, 0xfb, 0x90, 0) + [UInt8](repeating: 0, count: 413)
            let burst = Data(Array(repeating: frame, count: 210).joined())
            connection.send(content: headers + burst, completion: .idempotent)
            DispatchQueue.main.asyncAfter(deadline: .now() + 7.4) {
                connection.send(content: burst + burst + burst, completion: .idempotent)
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) { connection.cancel() }
            }
        }
    }
    listener.start(queue: .main)
    for _ in 0..<100 where (listener.port?.rawValue ?? 0) == 0 {
        try await Task.sleep(for: .milliseconds(20))
    }
    let port = try #require(listener.port)
    let url = try #require(URL(string: "http://127.0.0.1:\(port)/test"))
    var starts = 0
    var interruptions = 0
    let stream = AudioStream(url: url, volume: 0) { event in
        switch event {
        case .playing: starts += 1
        case .buffering, .ended: if starts > 0 { interruptions += 1 }
        case .title: break
        }
    }
    defer { stream.stop() }
    try await Task.sleep(for: .seconds(6))
    #expect(starts == 0)
    try await Task.sleep(for: .seconds(4))
    #expect(starts == 1)
    #expect(interruptions == 0)
}
