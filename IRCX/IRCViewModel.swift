import Foundation
import SwiftUI

@MainActor
final class IRCViewModel: ObservableObject {
    @Published var profile = IRCServerProfile.starter
    @Published var connectionState = "Not connected"
    @Published var channels: [String] = []
    @Published var selectedChannel = ""
    @Published var messages: [String: [IRCMessage]] = [:]
    @Published var members: [String] = []
    @Published var input = ""
    @Published var showingSettings = false

    private let client = IRCConnection()

    init() {
        client.onState = { [weak self] state in Task { @MainActor in self?.connectionState = state; self?.system(state) } }
        client.onLine = { [weak self] line in Task { @MainActor in self?.handle(line) } }
    }

    var isConnected: Bool { connectionState == "Connected" }

    func connect() {
        guard !profile.host.isEmpty, !profile.nickname.isEmpty else { system("Enter a server and nickname first."); return }
        channels = []
        messages = [:]
        connectionState = "Connecting…"
        client.connect(profile: profile)
        client.send("CAP LS 302")
        client.send("NICK \(profile.nickname)")
        client.send("USER \(profile.username) 0 * :\(profile.realName)")
    }

    func disconnect() {
        client.send("QUIT :Leaving IRC X")
        client.disconnect()
        connectionState = "Disconnected"
    }

    func join(_ raw: String) {
        let channel = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !channel.isEmpty else { return }
        let name = channel.hasPrefix("#") || channel.hasPrefix("&") ? channel : "#" + channel
        client.send("JOIN \(name)")
        if !channels.contains(name) { channels.append(name) }
        selectedChannel = name
    }

    func sendMessage() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !selectedChannel.isEmpty else { return }
        input = ""
        if text.hasPrefix("/") { command(text); return }
        client.send("PRIVMSG \(selectedChannel) :\(text)")
        append(IRCMessage(sender: profile.nickname, text: text), to: selectedChannel)
    }

    func command(_ raw: String) {
        let parts = raw.dropFirst().split(separator: " ", maxSplits: 1).map(String.init)
        guard let cmd = parts.first?.uppercased() else { return }
        let arg = parts.count > 1 ? parts[1] : ""
        switch cmd {
        case "JOIN": join(arg)
        case "PART": client.send("PART \(selectedChannel) :Leaving")
        case "NICK": if !arg.isEmpty { client.send("NICK \(arg)"); profile.nickname = arg }
        case "ME": client.send("PRIVMSG \(selectedChannel) :\u{1}ACTION \(arg)\u{1}"); append(IRCMessage(sender: profile.nickname, text: arg, kind: .action), to: selectedChannel)
        case "MSG":
            let p = arg.split(separator: " ", maxSplits: 1).map(String.init)
            if p.count == 2 { client.send("PRIVMSG \(p[0]) :\(p[1])") }
        case "QUIT": disconnect()
        default: client.send(raw)
        }
    }

    private func handle(_ line: String) {
        if line.hasPrefix("PING ") { client.send("PONG " + line.dropFirst(5)); return }
        let parsed = IRCLine(line)
        let command = parsed.command
        let nick = parsed.prefix.split(separator: "!").first.map(String.init) ?? parsed.prefix
        let target = parsed.params.first ?? ""
        let trailing = parsed.trailing

        switch command {
        case "001":
            client.send("CAP END")
            if !profile.autoJoin.isEmpty { join(profile.autoJoin) }
            system("Logged in as \(profile.nickname)")
        case "PRIVMSG":
            guard let body = trailing else { return }
            let channel = target.hasPrefix("#") || target.hasPrefix("&") ? target : nick
            let kind: IRCMessage.Kind = body.hasPrefix("\u{1}ACTION ") ? .action : .chat
            let clean = kind == .action ? String(body.dropFirst(8).dropLast()) : body
            append(IRCMessage(sender: nick, text: clean, kind: kind), to: channel)
        case "NOTICE":
            append(IRCMessage(sender: nick.isEmpty ? "Notice" : nick, text: trailing ?? target, kind: .notice), to: selectedChannel)
        case "JOIN":
            let channel = trailing ?? target
            if nick.lowercased() == profile.nickname.lowercased() {
                if !channels.contains(channel) { channels.append(channel) }
                selectedChannel = channel
            }
            if channel == selectedChannel && !members.contains(nick) { members.append(nick) }
            append(IRCMessage(sender: "IRC", text: "\(nick) joined \(channel)", kind: .system), to: channel)
        case "PART", "QUIT", "NICK":
            if command == "PART" || command == "QUIT" { members.removeAll { $0 == nick } }
            append(IRCMessage(sender: "IRC", text: line, kind: .system), to: selectedChannel)
        case "353":
            if let names = trailing { members = names.split(separator: " ").map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: "@+%~&")) } }
        case "433": system("Nickname is already in use.")
        case "ERROR": system(trailing ?? line)
        default:
            if command.first?.isNumber == true { system(trailing ?? line) }
        }
    }

    private func append(_ message: IRCMessage, to channel: String) {
        messages[channel, default: []].append(message)
        if !channels.contains(channel), !channel.isEmpty { channels.append(channel) }
    }

    private func system(_ text: String) {
        append(IRCMessage(sender: "IRC X", text: text, kind: .system), to: selectedChannel.isEmpty ? "Status" : selectedChannel)
    }
}

private struct IRCLine {
    let prefix: String
    let command: String
    let params: [String]
    let trailing: String?

    init(_ raw: String) {
        var rest = raw[...]
        var p = ""
        if rest.first == ":" {
            if let space = rest.firstIndex(of: " ") { p = String(rest[rest.index(after: rest.startIndex)..<space]); rest = rest[rest.index(after: space)...] }
        }
        let trailingValue: String?
        if let colon = rest.firstIndex(of: " :") {
            trailingValue = String(rest[rest.index(colon, offsetBy: 2)...])
            rest = rest[..<colon]
        } else { trailingValue = nil }
        let tokens = rest.split(separator: " ").map(String.init)
        prefix = p
        command = tokens.first ?? ""
        params = Array(tokens.dropFirst())
        trailing = trailingValue
    }
}
