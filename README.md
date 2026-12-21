# IRC X

A native SwiftUI IRC client for iPhone and iPad.

## Features
- IRC over TCP with optional TLS (6697 by default)
- Nickname and USER registration, PING/PONG keepalive
- Join channels, send and receive messages, member list updates
- Basic slash commands: `/join`, `/part`, `/nick`, `/me`, `/msg`, `/quit`
- iPhone and iPad adaptive layout
- GitHub Actions build artifact

## Build
Install XcodeGen, then run:

```sh
xcodegen generate
xcodebuild -project IRCX.xcodeproj -scheme IRCX -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO
```

The GitHub Actions workflow builds the unsigned app bundle. Installing on a device requires signing with an Apple development certificate.

## Default connection
Libera.Chat — `irc.libera.chat:6697` (TLS).
