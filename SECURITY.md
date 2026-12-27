# Security

If you find a way for this app to lose, damage or expose someone's files, please don't open a public issue. Use [**Report a vulnerability**](https://github.com/poloq-instruments/koduck-quackmera/security/advisories/new) instead, so it can be fixed first.

Only the latest release gets fixes. This is a hobby project, so please allow a few days for a reply.

## What the app can touch

- **The cameras you added:** read only.
- **The folders you chose:** it adds photos. If you turn on the option to remove empty `.sb` folders, it removes those. It deletes nothing else.
- **The network:** only to reconnect to a network folder you chose. macOS keeps the password, and the app never sees it.

Releases aren't signed with an Apple developer certificate. Each one comes with a SHA-256 checksum and is built on GitHub from the tagged source, which you can follow in the Actions tab.
