## Unreleased

* A successful read is no longer discarded when a later, overlapping read
  fails.
* `GroupSizes` can be encoded as JSON again.
* `select` accepts an `equals` callback for values that contain collections.
* Native announcements made while nobody listens are discarded instead of
  being replayed to the next listener, including across a Dart hot restart.
* Retired region codes are normalized consistently in `region` and `locale`.
* Invalid multibyte separators are handled safely on 32-bit Linux too.

## 0.1.0

* Breaking: `groupSizes` is a `GroupSizes` instead of a `List<int>`. It is
  read as a list is, by index, in a loop and with `length`, and two of them
  are equal when their sizes are, also inside a record or another value.
  Call `toList()` where a `List<int>` is needed.
* `select` reports a list the function makes only when its values change.
* The Android build takes the app's Android Gradle plugin and Kotlin. 0.0.1
  pinned its own, so an app on an older Android Gradle plugin, like 9.1.1,
  failed to configure the plugin.
* The native side is no longer asked to watch again when an earlier ask
  fails after a later one was made.

## 0.0.1

* Reads the device's locale settings from iOS, macOS, Android, Windows and
  Linux: the app's language, the system's language, the region, the number
  separators and the sizes of the groups of digits.
* Tells when they change, following each system's own notification.
* Compiles on the web, where every value is null.
