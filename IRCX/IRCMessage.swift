import Foundation

struct IRCMessage: Identifiable, Hashable {
    let id = UUID()
    let time: Date
    let sender: String
    let text: String
    let kind: Kind

    enum Kind: Hashable { case chat, action, notice, system }

    init(sender: String, text: String, kind: Kind = .chat, time: Date = .now) {
        self.sender = sender
        self.text = text
        self.kind = kind
        self.time = time
    }
}

struct IRCServerProfile: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var host: String
    var port: Int = 6697
    var nickname: String
    var username: String
    var realName: String
    var useTLS = true
    var autoJoin = "#irc"

    static let starter = IRCServerProfile(name: "Libera.Chat", host: "irc.libera.chat", nickname: "Cino", username: "cino", realName: "IRC X")
}
