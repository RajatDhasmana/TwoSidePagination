# ChatDemo

Requires Xcode 16.3+ and iOS 17+.

## Run
Open `ChatDemo.xcodeproj`, choose an iOS 17+ simulator and run.
For a real device, select your team under Signing & Capabilities.

## Behaviour
- Opens at message #250 (simulated last-read), placed at the top.
- Scroll up: loads 30 older messages. Scroll down: loads 30 newer ones.

## Check
- Position holds when older messages are inserted, including during a fast fling.
- No page loads until you scroll.
- Both ends stop at #0 and #499.
