// RUN: %target-typecheck-verify-swift -parse-as-library -disable-experimental-parser-round-trip -verify-additional-prefix disabled-
// RUN: %target-typecheck-verify-swift -parse-as-library -verify-additional-prefix enabled- -enable-experimental-feature ObjCDirect

// REQUIRES: asserts
// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// This test checks whether DECL_ATTR_FEATURE_REQUIREMENT is being applied correctly.
// It is expected to need occasional edits as experimental features are stabilized.

import Foundation

class ObjCDirectFeature: NSObject {
  @objcDirect func direct() {}
  // expected-disabled-error@-1 {{'objcDirect' attribute is only valid when experimental feature ObjCDirect is enabled}}
}
