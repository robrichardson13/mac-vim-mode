import ApplicationServices
import Darwin
import VimCore

extension ProcessStanding {
  static func current() -> ProcessStanding {
    ProcessStanding(hasPermission: AXIsProcessTrusted(), isExecutableOnDisk: isExecutableOnDisk())
  }

  // Asks the kernel, not the launch path: the app keeps its permission when its folder is only moved.
  private static func isExecutableOnDisk() -> Bool {
    var path = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
    return proc_pidpath(getpid(), &path, UInt32(path.count)) > 0
  }
}

extension TapLoss {
  var explanation: String {
    switch self {
    case .permissionLost: "Needs Accessibility"
    case .executableDeleted: "App was deleted from disk. Reinstall and reopen it."
    case .disabledRepeatedly: "Stopped: it was blocking the keyboard. Quit and reopen it."
    }
  }
}
