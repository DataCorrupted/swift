// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: %target-swift-emit-module-interface(%t/Mod.swiftinterface) %s \
// RUN:   -module-name Mod -enable-experimental-feature ObjCDirect

// The interface records the feature and not the Clang flag.
// RUN: %FileCheck %s --input-file %t/Mod.swiftinterface \
// RUN:   --implicit-check-not='fobjc-direct-precondition-thunk'

// Rebuilt with no flags: the interface itself has to enable the feature.
// RUN: %target-swift-typecheck-module-from-interface(%t/Mod.swiftinterface) \
// RUN:   -module-name Mod

// A compiler without the feature reads the '#else' copies.
// RUN: sed -e 's/-enable-experimental-feature ObjCDirect//' \
// RUN:   %t/Mod.swiftinterface > %t/NoFeature.swiftinterface
// RUN: %target-swift-typecheck-module-from-interface(%t/NoFeature.swiftinterface) \
// RUN:   -module-name Mod

// CHECK: swift-module-flags:{{.*}}-enable-experimental-feature ObjCDirect
// CHECK: #if compiler(>=5.3) && $ObjCDirect
// CHECK-NEXT: @objc @objcDirect final public func lookup()
// CHECK-NEXT: #else
// CHECK-NEXT: @nonobjc final public func lookup()
// CHECK-NEXT: #endif
// A member not written 'final' prints the 'final' that '@objcDirect' implies.
// CHECK: #if compiler(>=5.3) && $ObjCDirect
// CHECK-NEXT: @objc @objcDirect final public var count: Swift::Int
// CHECK-NEXT: #else
// CHECK-NEXT: @nonobjc final public var count: Swift::Int
// CHECK-NEXT: #endif
// CHECK: #if compiler(>=5.3) && $ObjCDirect
// CHECK-NEXT: @objc @objcDirect final public var level: Swift::Int {
// CHECK-NEXT: @objc get
// CHECK-NEXT: @objc set
// CHECK-NEXT: }
// CHECK-NEXT: #else
// CHECK-NEXT: @nonobjc final public var level: Swift::Int {
// CHECK-NEXT: {{^ *}}get
// CHECK-NEXT: {{^ *}}set
// CHECK-NEXT: }
// CHECK-NEXT: #endif
// CHECK: #if compiler(>=5.3) && $ObjCDirect
// CHECK-NEXT: @objc @objcDirect final public subscript(i: Swift::Int) -> Swift::Int {
// CHECK-NEXT: @objc get
// CHECK-NEXT: }
// CHECK-NEXT: #else
// CHECK-NEXT: @nonobjc final public subscript(i: Swift::Int) -> Swift::Int {
// CHECK-NEXT: {{^ *}}get
// CHECK-NEXT: }
// CHECK-NEXT: #endif
// CHECK: #if compiler(>=5.3) && $ObjCDirect
// CHECK-NEXT: @objc @objcDirect final public class func shared() -> Mod::Cache
// CHECK-NEXT: #else
// CHECK-NEXT: @nonobjc final public class func shared() -> Mod::Cache
// CHECK-NEXT: #endif
// CHECK: extension Mod::Cache {
// CHECK-NEXT: #if compiler(>=5.3) && $ObjCDirect
// CHECK-NEXT: @objc @objcDirect final public func reset()
// CHECK-NEXT: #else
// CHECK-NEXT: @nonobjc final public func reset()
// CHECK-NEXT: #endif

import Foundation

@objc public class Cache: NSObject {
  @objcDirect public final func lookup() {}
  @objcDirect public var count: Int = 0
  @objcDirect public var level: Int {
    get { 0 }
    set {}
  }
  @objcDirect public subscript(i: Int) -> Int { i }
  @objcDirect public class func shared() -> Cache { Cache() }
}

extension Cache {
  @objcDirect public func reset() {}
}

@inlinable public func total(_ cache: Cache) -> Int {
  cache.lookup()
  cache.reset()
  cache.level = cache[0]
  return cache.count + Cache.shared().level
}
