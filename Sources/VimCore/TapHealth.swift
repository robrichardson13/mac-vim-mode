import Foundation

/// Why the keyboard tap was given up.
public enum TapLoss: Equatable, Sendable {
  case permissionLost
  case executableDeleted
  case disabledRepeatedly
}

/// What the running process needs before its tap may sit in front of the keyboard.
public struct ProcessStanding: Equatable, Sendable {
  public let hasPermission: Bool
  public let isExecutableOnDisk: Bool

  public init(hasPermission: Bool, isExecutableOnDisk: Bool) {
    self.hasPermission = hasPermission
    self.isExecutableOnDisk = isExecutableOnDisk
  }

  public var loss: TapLoss? {
    if !isExecutableOnDisk { return .executableDeleted }
    if !hasPermission { return .permissionLost }
    return nil
  }
}

/// Decides whether a tap that macOS disabled may be switched back on. macOS never tells the app
/// that it refused a returned key, so being disabled repeatedly is the only sign of it.
public struct TapHealth: Sendable {
  public static let allowedDisables = 2
  public static let window: TimeInterval = 300

  private var disables: [TimeInterval] = []

  public init() {}

  /// Nil means the tap may be re-enabled. `now` is in seconds on any clock that never goes back.
  public mutating func lossAfterDisable(at now: TimeInterval, standing: ProcessStanding) -> TapLoss? {
    disables = disables.filter { now - $0 < Self.window } + [now]
    if let loss = standing.loss { return loss }
    return disables.count > Self.allowedDisables ? .disabledRepeatedly : nil
  }
}
