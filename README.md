# Liquid Glass reference

Lossless pictures of the stock iOS 27 components, to compare a reimplementation of Liquid Glass with the original.

A small app shows one component at a time over a background that is known to the pixel, and a UI test takes the
pictures in the iOS simulator of a GitHub runner. No Mac is needed, and nothing but public API is used, except to lock
the phone.

```sh
gh workflow run capture -f plan=tabbar     # any file of plans/
gh run watch
gh run download -n tabbar -D pictures
```

- `plans/`: what to capture, a line a picture. `Stage/Scenes.swift` lists the scenes and `Stage/Backdrop.swift` the
  backgrounds; `StageUITests/Capture.swift` describes the gestures.
- Pictures are not kept here. The artifact of a run lasts a day.

Not affiliated with Apple. iOS, SF Symbols and Liquid Glass belong to Apple Inc.
