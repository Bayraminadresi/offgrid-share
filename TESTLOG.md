# TESTLOG — Off-Grid Share

Phones: **A = Nothing Phone (1), Android 15 (API 35)** · **B = Huawei MatePad 11.5 S, Android 12 (API 31, no Google services)**.
Mark each line ✅ or ❌ + a short note. PC tests: `flutter test` → 25/25 passed (2026-11-28).

The early B-mode spike buttons (T03–T05, T12–T13, T16) live in git tag `debug-spike`
(`git checkout debug-spike`, long-press the Home title). The real app covers the same paths below.

## B mode spike (T03–T05, T16)
- [ ] A "Create network" → QR shows; B's Wi-Fi list shows the SSID; "Close network" → SSID disappears (T03, T24)
- [ ] B "Join network" → scans QR → Android "Connect" dialog → tap → B shows "Connected to A" (T04, T25)
- [ ] Mobile data ON on both: B mode still works (T05)
- [x] Roles swapped (B hosts, A joins) → works (T05). ✅ 2026-12-02: B created the network, A joined by QR (1.0.7).
- [ ] Hosting phone lost its own Wi-Fi while hosting? A: ___ B: ___ (T05)
- [ ] Android 12 (B) with location OFF → "Create network" sends you to location settings (T29)
- [ ] B → A 1 GB over the hotspot: same code on both, file in `Download/Off-Grid Share`, speed ___ MB/s (T16)

## Files (T12–T13)
- [x] Small photo picked from shared storage is sent and written to Downloads on both phones (T12, T13). ✅ 2026-12-02 after 1.0.7. Before 1.0.7 sending failed at once with "A file could not be read or saved": shared-storage fds from MediaProvider (FUSE, lower FS) cannot be re-opened through /proc/self/fd, so files now stream through a pipe.
- Found 2026-12-02: joining failed without Android's Connect dialog when Wi-Fi was off on the joining phone → 1.0.5 explains it and opens the Wi-Fi panel. The QR scanner opened in landscape → 1.0.6 follows the phone's rotation.
- [ ] Pick a ≥1 GB video and send: no crash, arrives with the same size (T12)
- [ ] Receiving the same name twice → `name (1).ext` (T13)
- [ ] Cancel mid-file → no half file left in `Download/Off-Grid Share` (T13, T11)

## A mode, same Wi-Fi (T17–T23)
- [ ] Clean install: tour opens; choosing Türkçe switches texts; it does not show again (T17)
- [ ] Two phones on the same Wi-Fi see each other within 5 s; closing the app on one removes it from the other's list (T18)
- [ ] App to background → disappears from the other list; back → reappears (T19)
- [ ] Pick files → bottom bar "N files · size"; tap a phone without files → "Pick files first" (T20)
- [ ] A → B 3 files: progress and speed move, ends with "Sent"; Cancel in the middle → both show "Cancelled" (T21)
- [ ] First send: same code on both; accept → incoming dialog on B; second send: no code; Reject → sender shows "Rejected" (T22)
- [ ] 2 GB with both screens off → file complete, notification showed progress (T23). Huawei with battery optimisation ON: ___ OFF: ___

## B mode usable (T24–T25)
- [x] No shared Wi-Fi: B scans A's QR, taps "Connect" → both see each other, no code asked; B → A and A → B both work (T25). ✅ 2026-12-02 with roles swapped (B hosted): a photo went A → B and B → A, same size, in `Download/Off-Grid Share` on both (1.0.7).
- [ ] Host goes back to Home: banner "Your network is on"; "Close network" from the banner closes it (T24)

## Remaining screens (T26–T30)
- [ ] Gallery → 3 photos → Share → Off-Grid Share → Home shows "3 files"; tap a phone → sent (T26, cold start and app already open)
- [ ] History shows one sent and one received entry; tapping a received file opens it (T27)
- [ ] Rename the phone → new name in the other phone's list; delete a pairing → next send asks for the code (T28)
- [ ] Deny the Wi-Fi permission → explanation + "Open settings" (T29)
- [ ] During a transfer turn off the receiver's Wi-Fi → sender shows "Connection lost"; send to a busy phone → "Busy" (T30)

## Full flows (T31)
- [ ] 4 GB single file A → B (same Wi-Fi): arrives complete, speed ___ MB/s
- [ ] PRD §3 A flow end to end on both phones
- [ ] PRD §3 B flow end to end on both phones, both directions

## Keep sending (1.1.1)
- [ ] After a send ends: "Add files for <phone>" → pick → files go to the same phone without QR or code; the receiver only taps Accept
- [ ] Receiver: "Send files back" → pick → files go straight back

## Speed (1.2.0)
- [ ] Send a ≥1 GB video over "Receive files" (QR): the end screen shows "Average __ MB/s · time" and "Wi-Fi: __ GHz · __ Mbps" on the sending phone. Band: ___ Average: ___
- [ ] Same on a shared Wi-Fi: Band ___ Average ___
- [ ] File arrives complete (same size, opens); cancelling midway leaves no half file
