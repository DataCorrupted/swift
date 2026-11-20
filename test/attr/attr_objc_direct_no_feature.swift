// REQUIRES: objc_interop

// RUN: %target-typecheck-verify-swift

import Foundation

@objc
class NoFeatureClass: NSObject {
  @objcDirect
  public final func foo() { return }
  // expected-error@-2 {{'objcDirect' attribute is only valid when experimental feature ObjCDirect is enabled}}

  // Checked first, so a 'dynamic' member still reports the missing feature.
  @objcDirect
  public dynamic func dynamicMethod() { return }
  // expected-error@-2 {{'objcDirect' attribute is only valid when experimental feature ObjCDirect is enabled}}

  // The rejected attribute doesn't make the member 'final'.
  @objcDirect
  open func notFinal() { return }
  // expected-error@-2 {{'objcDirect' attribute is only valid when experimental feature ObjCDirect is enabled}}
}

class NoFeatureSubclass: NoFeatureClass {
  override func notFinal() {}
}
