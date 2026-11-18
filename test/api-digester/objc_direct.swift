// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: %target-swift-frontend -emit-module -o %t/Lib.swiftmodule -module-name Lib \
// RUN:   -emit-abi-descriptor-path %t/before.json %s -DBASELINE \
// RUN:   -enable-experimental-feature ObjCDirect
// RUN: %target-swift-frontend -emit-module -o %t/Lib.swiftmodule -module-name Lib \
// RUN:   -emit-abi-descriptor-path %t/after.json %s \
// RUN:   -enable-experimental-feature ObjCDirect
// RUN: %api-digester -diagnose-sdk -print-module --input-paths %t/before.json \
// RUN:   -input-paths %t/after.json -o %t/result.txt
// RUN: %FileCheck %s --implicit-check-not=loses < %t/result.txt

import Foundation

#if BASELINE

open class C: NSObject {
  @objc public func gains() {}
  @objcDirect public func loses() {}
}

#else

open class C: NSObject {
  @objcDirect public func gains() {}
  @objc public func loses() {}
}

#endif

// Adding '@objcDirect' breaks API, since it rules out overrides and dynamic
// lookup. Removing it doesn't.
// CHECK: Lib: Func C.gains() is now with @objcDirect
