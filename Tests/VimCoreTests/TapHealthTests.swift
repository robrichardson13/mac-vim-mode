import Testing

@testable import VimCore

private let healthy = ProcessStanding(hasPermission: true, isExecutableOnDisk: true)

@Test func beingDisabledRarelyKeepsTheTap() {
  var health = TapHealth()
  for hour in 0..<10 {
    #expect(health.lossAfterDisable(at: Double(hour) * 3600, standing: healthy) == nil)
  }
}

@Test func theThirdDisableInAShortSpanGivesUpTheTap() {
  var health = TapHealth()
  #expect(health.lossAfterDisable(at: 0, standing: healthy) == nil)
  #expect(health.lossAfterDisable(at: 40, standing: healthy) == nil)
  #expect(health.lossAfterDisable(at: 80, standing: healthy) == .disabledRepeatedly)
}

@Test func oldDisablesStopCounting() {
  var health = TapHealth()
  _ = health.lossAfterDisable(at: 0, standing: healthy)
  _ = health.lossAfterDisable(at: 200, standing: healthy)
  #expect(health.lossAfterDisable(at: 310, standing: healthy) == nil)
}

@Test func beingDisabledWithoutPermissionGivesUpAtOnce() {
  var health = TapHealth()
  let standing = ProcessStanding(hasPermission: false, isExecutableOnDisk: true)
  #expect(health.lossAfterDisable(at: 0, standing: standing) == .permissionLost)
}

@Test func aDeletedExecutableIsALossEvenWhilePermissionStillReadsAsGranted() {
  var health = TapHealth()
  let standing = ProcessStanding(hasPermission: true, isExecutableOnDisk: false)
  #expect(standing.loss == .executableDeleted)
  #expect(health.lossAfterDisable(at: 0, standing: standing) == .executableDeleted)
}

@Test func aDeletedExecutableIsReportedBeforeMissingPermission() {
  // Lost permission waits for a new grant, which can't help a deleted app.
  #expect(ProcessStanding(hasPermission: false, isExecutableOnDisk: false).loss == .executableDeleted)
}
