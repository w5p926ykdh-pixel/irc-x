import SwiftUI
import UIKit

/// IRC adaptation of the Element X room experience:
/// split-view navigation, compact room header, timeline-style messages,
/// sender identity rows and the floating rounded composer.
struct ContentView: View {
    @StateObject private var model = IRCViewModel()
    @State private var showingJoinChannel = false
    @State private var channelToJoin = ""

    private var selectedChannelBinding: Binding<String?> {
        Binding(
            get: { model.selectedChannel.isEmpty ? nil : model.selectedChannel },
            set: { model.selectedChannel = $0 ?? "" }
        )
    }

    var body: some View {
        NavigationSplitView {
            channelList
                .navigationTitle("Chats")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        connectionIndicator
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showingJoinChannel = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("Join channel")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            model.showingSettings = true
                        } label: {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel("Connection settings")
                    }
                }
        } detail: {
            if model.selectedChannel.isEmpty {
                welcome
            } else {
                room
            }
        }
        .navigationSplitViewStyle(.balanced)
        .tint(ElementXStyle.accent)
        .sheet(isPresented: $model.showingSettings) {
            settings
        }
        .alert("Join channel", isPresented: $showingJoinChannel) {
            TextField("#channel", text: $channelToJoin)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Cancel", role: .cancel) { channelToJoin = "" }
            Button("Join") {
                model.join(channelToJoin)
                channelToJoin = ""
            }
        } message: {
            Text("Enter an IRC channel name.")
        }
    }

    private var channelList: some View {
        List(selection: selectedChannelBinding) {
            Section {
                if model.channels.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "number")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("No channels yet")
                            .font(.subheadline.weight(.medium))
                        Text("Connect to a network, then join a channel.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(model.channels, id: \.self) { channel in
                        Label {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(channel)
                                    .font(.body.weight(model.selectedChannel == channel ? .semibold : .regular))
                                Text(model.messages[channel]?.last?.text ?? "No messages yet")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        } icon: {
                            channelAvatar(channel)
                        }
                        .tag(channel as String?)
                        .padding(.vertical, 4)
                    }
                }
            } header: {
                Text("NETWORK")
            }

            Section {
                HStack(spacing: 8) {
                    Circle()
                        .fill(model.isConnected ? ElementXStyle.success : ElementXStyle.warning)
                        .frame(width: 8, height: 8)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.profile.name)
                            .font(.subheadline.weight(.medium))
                        Text(model.connectionState)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .listRowBackground(Color.clear)
            } header: {
                Text("CONNECTION")
            }
        }
        .listStyle(.sidebar)
        .background(ElementXStyle.canvas)
    }

    private var welcome: some View {
        VStack(spacing: 20) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 42, weight: .regular))
                .foregroundStyle(ElementXStyle.accent)
                .frame(width: 88, height: 88)
                .background(ElementXStyle.accent.opacity(0.10), in: Circle())

            VStack(spacing: 8) {
                Text("Your conversations")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(model.isConnected
                     ? "Choose a channel or join a new one."
                     : "Connect to an IRC network to start chatting.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)
            }

            Button {
                if model.isConnected {
                    showingJoinChannel = true
                } else {
                    model.showingSettings = true
                }
            } label: {
                Label(model.isConnected ? "Join a channel" : "Connect to a network",
                      systemImage: model.isConnected ? "number" : "network")
                    .frame(minWidth: 210)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Text(model.connectionState)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ElementXStyle.canvas.ignoresSafeArea())
        .navigationTitle("IRC X")
    }

    private var room: some View {
        VStack(spacing: 0) {
            roomHeader

            Divider()
                .overlay(ElementXStyle.separator)

            timeline

            composer
        }
        .background(ElementXStyle.canvas.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showingJoinChannel = true
                    } label: {
                        Label("Join channel", systemImage: "number")
                    }
                    Button {
                        model.showingSettings = true
                    } label: {
                        Label("Connection settings", systemImage: "gearshape")
                    }
                    Button(role: .destructive) {
                        model.disconnect()
                    } label: {
                        Label("Disconnect", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                }
            }
        }
    }

    private var roomHeader: some View {
        HStack(spacing: 10) {
            channelAvatar(model.selectedChannel, size: 38)

            VStack(alignment: .leading, spacing: 2) {
                Text(model.selectedChannel)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text("\(model.members.count) members")
                    Text("·")
                    Text(model.isConnected ? "Connected" : model.connectionState)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }

            Spacer()

            Button {
                model.showingSettings = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Channel information")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(ElementXStyle.canvas)
    }

    private var timeline: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if (model.messages[model.selectedChannel] ?? []).isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "text.bubble")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                            Text("No messages")
                                .font(.subheadline.weight(.medium))
                            Text("Messages in this channel will appear here.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 70)
                    }

                    ForEach(model.messages[model.selectedChannel] ?? []) { message in
                        timelineItem(message)
                            .id(message.id)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: model.messages[model.selectedChannel]?.count ?? 0) { _ in
                guard let last = model.messages[model.selectedChannel]?.last else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(last.id, anchor: .bottom)
                }
            }
        }
    }

    @ViewBuilder
    private func timelineItem(_ message: IRCMessage) -> some View {
        switch message.kind {
        case .system:
            HStack(spacing: 10) {
                Rectangle().fill(ElementXStyle.separator).frame(height: 1)
                Text(message.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Rectangle().fill(ElementXStyle.separator).frame(height: 1)
            }
            .padding(.vertical, 3)

        case .notice:
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "info.circle")
                    .foregroundStyle(ElementXStyle.info)
                VStack(alignment: .leading, spacing: 3) {
                    Text(message.sender)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(message.text)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Spacer(minLength: 0)
            }

        case .chat, .action:
            HStack(alignment: .top, spacing: 10) {
                senderAvatar(message.sender)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(message.sender)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ElementXStyle.nameColor(for: message.sender))
                        Text(message.time, style: .time)
                            .font(.system(size: 11))
                            .foregroundStyle(.tertiary)
                    }
                    Text(message.kind == .action ? "· \(message.text)" : message.text)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contextMenu {
                Button {
                    UIPasteboard.general.string = message.text
                } label: {
                    Label("Copy message", systemImage: "doc.on.doc")
                }
                Button {
                    model.input = "/msg \(message.sender) "
                } label: {
                    Label("Message user", systemImage: "paperplane")
                }
            }
        }
    }

    private var composer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            Menu {
                Button {
                    model.input = "/me "
                } label: {
                    Label("Action", systemImage: "person.wave")
                }
                Button {
                    model.input = "/join #"
                } label: {
                    Label("Join channel", systemImage: "number")
                }
                Button {
                    model.input = "/nick "
                } label: {
                    Label("Change nickname", systemImage: "person.crop.circle")
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 38, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More message actions")

            HStack(alignment: .bottom, spacing: 8) {
                TextField("Message", text: $model.input, axis: .vertical)
                    .font(.body)
                    .lineLimit(1...5)
                    .textFieldStyle(.plain)
                    .padding(.vertical, 11)
                    .onSubmit { model.sendMessage() }

                Button {
                    model.sendMessage()
                } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(ElementXStyle.accent, in: Circle())
                }
                .disabled(model.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(model.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1)
                .padding(.bottom, 5)
                .accessibilityLabel("Send message")
            }
            .padding(.leading, 14)
            .padding(.trailing, 7)
            .background {
                RoundedRectangle(cornerRadius: 21, style: .continuous)
                    .fill(ElementXStyle.composerBackground)
                    .overlay {
                        RoundedRectangle(cornerRadius: 21, style: .continuous)
                            .stroke(ElementXStyle.composerBorder, lineWidth: 0.7)
                    }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 9)
        .padding(.bottom, 10)
        .background(ElementXStyle.canvas)
    }

    private func channelAvatar(_ channel: String, size: CGFloat = 34) -> some View {
        ZStack {
            Circle().fill(ElementXStyle.avatarBackground(for: channel))
            Text("#")
                .font(.system(size: size * 0.48, weight: .medium, design: .rounded))
                .foregroundStyle(ElementXStyle.avatarForeground(for: channel))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func senderAvatar(_ sender: String) -> some View {
        ZStack {
            Circle().fill(ElementXStyle.avatarBackground(for: sender))
            Text(String(sender.prefix(1)).uppercased())
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(ElementXStyle.avatarForeground(for: sender))
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }

    private var connectionIndicator: some View {
        Circle()
            .fill(model.isConnected ? ElementXStyle.success : ElementXStyle.warning)
            .frame(width: 8, height: 8)
            .accessibilityLabel(model.connectionState)
    }

    private var settings: some View {
        NavigationStack {
            Form {
                Section("Server") {
                    TextField("Network name", text: $model.profile.name)
                    TextField("Server hostname", text: $model.profile.host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Port", value: $model.profile.port, format: .number)
                        .keyboardType(.numberPad)
                    Toggle("Use TLS encryption", isOn: $model.profile.useTLS)
                }

                Section("Identity") {
                    TextField("Nickname", text: $model.profile.nickname)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Username", text: $model.profile.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("Real name", text: $model.profile.realName)
                    TextField("Auto-join channel", text: $model.profile.autoJoin)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    Button {
                        model.connect()
                        model.showingSettings = false
                    } label: {
                        Label("Connect", systemImage: "bolt.horizontal.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(model.profile.host.isEmpty || model.profile.nickname.isEmpty)

                    if model.isConnected {
                        Button(role: .destructive) {
                            model.disconnect()
                            model.showingSettings = false
                        } label: {
                            Text("Disconnect")
                        }
                    }
                }

                Section("IRC commands") {
                    Text("/join #channel · /part · /nick name · /me action · /msg nick message · /quit")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("About") {
                    LabeledContent("Interface", value: "Element X-inspired")
                    LabeledContent("Protocol", value: "IRC")
                }
            }
            .navigationTitle("Connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { model.showingSettings = false }
                }
            }
        }
    }
}

/// Small adaptive palette matching Element X's semantic canvas, text, border and avatar roles.
private enum ElementXStyle {
    static let canvas = Color(uiColor: .systemBackground)
    static let composerBackground = Color(uiColor: .secondarySystemBackground)
    static let composerBorder = Color(uiColor: .separator).opacity(0.65)
    static let separator = Color(uiColor: .separator).opacity(0.5)
    static let accent = Color(red: 0.20, green: 0.48, blue: 0.72)
    static let success = Color(red: 0.16, green: 0.62, blue: 0.43)
    static let warning = Color(red: 0.82, green: 0.58, blue: 0.18)
    static let info = Color(red: 0.22, green: 0.48, blue: 0.78)

    static func avatarBackground(for value: String) -> Color {
        let colors: [Color] = [
            Color(red: 0.88, green: 0.93, blue: 0.99),
            Color(red: 0.91, green: 0.94, blue: 0.88),
            Color(red: 0.97, green: 0.91, blue: 0.86),
            Color(red: 0.94, green: 0.89, blue: 0.96),
            Color(red: 0.88, green: 0.94, blue: 0.93),
            Color(red: 0.97, green: 0.92, blue: 0.83)
        ]
        return colors[abs(value.unicodeScalars.reduce(0) { $0 + Int($1.value) }) % colors.count]
    }

    static func avatarForeground(for value: String) -> Color {
        let colors: [Color] = [
            Color(red: 0.18, green: 0.39, blue: 0.68),
            Color(red: 0.31, green: 0.48, blue: 0.27),
            Color(red: 0.66, green: 0.37, blue: 0.20),
            Color(red: 0.49, green: 0.32, blue: 0.63),
            Color(red: 0.20, green: 0.48, blue: 0.43),
            Color(red: 0.60, green: 0.43, blue: 0.18)
        ]
        return colors[abs(value.unicodeScalars.reduce(0) { $0 + Int($1.value) }) % colors.count]
    }

    static func nameColor(for value: String) -> Color {
        avatarForeground(for: value)
    }
}
