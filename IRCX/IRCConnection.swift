import Foundation
import Network

final class IRCConnection {
    var onLine: ((String) -> Void)?
    var onState: ((String) -> Void)?
    private var connection: NWConnection?
    private var buffer = ""

    func connect(profile: IRCServerProfile) {
        disconnect()
        buffer = ""
        let tls = NWProtocolTLS.Options()
        let parameters = profile.useTLS ? NWParameters(tls: tls, tcp: NWProtocolTCP.Options()) : .tcp
        let host = NWEndpoint.Host(profile.host)
        guard let port = NWEndpoint.Port(rawValue: UInt16(clamping: profile.port)) else {
            onState?("Invalid port")
            return
        }
        let conn = NWConnection(host: host, port: port, using: parameters)
        connection = conn
        conn.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready: self?.onState?("Connected")
            case .failed(let error): self?.onState?("Connection failed: \(error.localizedDescription)")
            case .cancelled: self?.onState?("Disconnected")
            case .waiting(let error): self?.onState?("Waiting: \(error.localizedDescription)")
            default: break
            }
        }
        conn.start(queue: .global(qos: .userInitiated))
        receive(on: conn)
    }

    func send(_ line: String) {
        guard let connection else { return }
        let data = Data((line + "\r\n").utf8)
        connection.send(content: data, completion: .contentProcessed { [weak self] error in
            if let error { self?.onState?("Send failed: \(error.localizedDescription)") }
        })
    }

    func disconnect() {
        connection?.cancel()
        connection = nil
    }

    private func receive(on conn: NWConnection) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 16_384) { [weak self] data, _, complete, error in
            guard let self else { return }
            if let data, !data.isEmpty, let chunk = String(data: data, encoding: .utf8) {
                self.buffer += chunk
                while let range = self.buffer.range(of: "\r\n") {
                    let line = String(self.buffer[..<range.lowerBound])
                    self.buffer.removeSubrange(..<range.upperBound)
                    self.onLine?(line)
                }
            }
            if let error { self.onState?("Network error: \(error.localizedDescription)") }
            else if complete { self.onState?("Disconnected") }
            else { self.receive(on: conn) }
        }
    }
}
