import SwiftUI

struct ContentView: View {
    @StateObject private var model = IRCViewModel()
    @State private var newChannel = ""

    var body: some View {
        NavigationStack {
            Group {
                if model.channels.isEmpty {
                    welcome
                } else {
                    HStack(spacing: 0) {
                        channelSidebar
                        Divider()
                        chat
                    }
                }
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("IRC X")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Circle().fill(model.isConnected ? .green : .orange).frame(width: 8, height: 8)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { model.showingSettings = true } label: { Image(systemName: "slider.horizontal.3") }
                }
            }
            .sheet(isPresented: $model.showingSettings) { settings }
        }
        .tint(.indigo)
    }

    private var welcome: some View {
        VStack(spacing: 18) {
            Image(systemName: "bubble.left.and.bubble.right.fill").font(.system(size: 54)).foregroundStyle(.indigo)
            Text("IRC, without the 1998 interface").font(.title2.bold())
            Text("Connect to a network, join channels and chat in real time.").foregroundStyle(.secondary).multilineTextAlignment(.center)
            Text(model.connectionState).font(.caption).foregroundStyle(.secondary)
            Button { model.showingSettings = true } label: {
                Label(model.isConnected ? "Add a channel" : "Set up a server", systemImage: "network").frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).controlSize(.large).padding(.horizontal, 32)
        }.padding(28).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var channelSidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("CHANNELS").font(.caption2.bold()).foregroundStyle(.secondary)
                Spacer()
                Button { newChannel = ""; model.showingSettings = true } label: { Image(systemName: "plus.circle") }
            }.padding(.horizontal, 10).padding(.top, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(model.channels, id: \.self) { channel in
                        Button { model.selectedChannel = channel } label: {
                            Text(channel).font(.system(.subheadline, design: .rounded).weight(model.selectedChannel == channel ? .bold : .regular))
                                .foregroundStyle(model.selectedChannel == channel ? .white : .primary)
                                .padding(.horizontal, 10).padding(.vertical, 9).frame(maxWidth: .infinity, alignment: .leading)
                                .background(model.selectedChannel == channel ? Color.indigo : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal, 6)
            }
            Spacer(minLength: 0)
            Text(model.connectionState).font(.caption2).foregroundStyle(.secondary).lineLimit(2).padding(10)
        }.frame(width: 132).background(Color(uiColor: .secondarySystemGroupedBackground))
    }

    private var chat: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.selectedChannel.isEmpty ? "Status" : model.selectedChannel).font(.headline)
                    Text("\(model.members.count) members").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.disconnect() } label: { Image(systemName: "rectangle.portrait.and.arrow.right").foregroundStyle(.secondary) }
            }.padding()
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(model.messages[model.selectedChannel] ?? []) { message in
                            messageRow(message).id(message.id)
                        }
                    }.padding()
                }
                .onChange(of: model.messages[model.selectedChannel]?.count ?? 0) { _ in
                    if let last = model.messages[model.selectedChannel]?.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                }
            }
            Divider()
            HStack(spacing: 9) {
                TextField("Message or /command", text: $model.input, axis: .vertical).lineLimit(1...4).textFieldStyle(.roundedBorder)
                    .onSubmit { model.sendMessage() }
                Button { model.sendMessage() } label: { Image(systemName: "arrow.up.circle.fill").font(.system(size: 30)) }
                    .disabled(model.input.trimmingCharacters(in: .whitespaces).isEmpty)
            }.padding(10)
        }
    }

    @ViewBuilder private func messageRow(_ message: IRCMessage) -> some View {
        if message.kind == .system || message.kind == .notice {
            Text(message.text).font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(message.sender).font(.caption.bold()).foregroundStyle(.indigo)
                    Text(message.time, style: .time).font(.system(size: 10)).foregroundStyle(.tertiary)
                }
                Text(message.kind == .action ? "* \(message.sender) \(message.text)" : message.text).font(.body).textSelection(.enabled)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var settings: some View {
        NavigationStack {
            Form {
                Section("Server") {
                    TextField("Network name", text: $model.profile.name)
                    TextField("Server hostname", text: $model.profile.host).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Port", value: $model.profile.port, format: .number).keyboardType(.numberPad)
                    Toggle("Use TLS encryption", isOn: $model.profile.useTLS)
                }
                Section("Identity") {
                    TextField("Nickname", text: $model.profile.nickname).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Username", text: $model.profile.username).textInputAutocapitalization(.never).autocorrectionDisabled()
                    TextField("Real name", text: $model.profile.realName)
                    TextField("Auto-join channel", text: $model.profile.autoJoin).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section {
                    Button { model.connect(); model.showingSettings = false } label: {
                        Label("Connect", systemImage: "bolt.horizontal.circle.fill").frame(maxWidth: .infinity)
                    }.disabled(model.profile.host.isEmpty || model.profile.nickname.isEmpty)
                    if model.isConnected {
                        Button(role: .destructive) { model.disconnect(); model.showingSettings = false } label: { Text("Disconnect") }
                    }
                }
                Section("IRC commands") {
                    Text("/join #channel · /part · /nick name · /me action · /msg nick message · /quit").font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Connection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { model.showingSettings = false } } }
        }
    }
}
