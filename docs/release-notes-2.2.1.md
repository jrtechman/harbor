**Launch at login works again.** macOS can refuse apps that aren't signed with an Apple Developer ID ("Operation not permitted"). Harbor now falls back to its own startup file when that happens. Turning the switch off removes it.

Harbor isn't signed with an Apple Developer ID. The first time, right-click it and choose Open, or use System Settings > Privacy & Security > Open Anyway. Needs macOS 14 or later.
