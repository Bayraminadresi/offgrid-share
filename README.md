<p align="center"><img src="docs/logo.svg" width="120" alt="Off-Grid Share logo"></p>

<h1 align="center">Off-Grid Share</h1>

<p align="center"><b>Send files from phone to phone. No internet, no server, no account. End-to-end encrypted.</b></p>

<p align="center"><a href="https://github.com/Bayraminadresi/offgrid-share/releases/latest/download/Off-Grid-Share-arm64-v8a.apk"><b>⬇ Download Off-Grid-Share-arm64-v8a.apk</b></a><br>Android 11+ · 19 MB</p>

---

Most "nearby share" apps need the same Wi-Fi, a Google account or a server in the middle. Off-Grid Share connects two Android phones directly and works even where there is no Wi-Fi at all.

## How it works

- **Share files:** pick files or photos, then choose a phone. Phones on the same Wi-Fi show up by themselves (mDNS).
- **Receive files:** no shared Wi-Fi? The receiving phone taps *Receive files*: Android opens a temporary, internet-free Wi-Fi and the app shows a QR code. The sender taps *Scan the receiver's QR code* and *Connect*, and the files go straight away.
- **Keep sending:** after a transfer, *Add files* sends more files to the same phone right away, with no QR or code again. *Send to another phone* keeps the same files, and the receiver can *Send files back* the same way.
- **Open and find files:** tap any sent or received file to open it. Home shows your recent files; History keeps the rest.

Photos, videos and any other file, many at once, of any size (files are streamed, never loaded into memory).

## Privacy and security

- **Nothing leaves your phone** except to the phone you choose. Files go directly over the local network.
- **End-to-end encrypted (TLS).** Every phone creates its own key on first start. The first time two phones connect, both show the same 6-digit code; after you confirm it they are paired and the key is checked on every transfer. Joining with the QR code pairs the phones without a code, because the QR carries the key fingerprint.
- **Nothing is saved without your OK.** Every incoming transfer has to be accepted. Each file is checked with SHA-256 after it arrives.
- **No server, no account, no analytics, no ads, no crash reports.** The app only connects to local IP addresses.
- **Why the "internet" permission?** Android requires it for any network socket, even a local one. The app never talks to the internet. App data, including the phone's key, is excluded from cloud backups and device-to-device transfers.
- **Open source.** Anyone can check that the app does exactly what is described here.

Received files are saved to `Download/Off-Grid Share`. English and Turkish. Light, dark or system theme. **Share the app** from Settings: send the download link, or the app file itself over Quick Share or Bluetooth, without internet.
