// REQUIRES: objc_interop
// REQUIRES: concurrency
// REQUIRES: swift_feature_ObjCDirect

// '@objcDirect' implies '@objc' however early IsObjCRequest is evaluated.

// RUN: %target-swift-frontend -emit-ir -enable-experimental-feature ObjCDirect %s | %FileCheck %s
// RUN: %target-swift-frontend -emit-ir -swift-version 6 -parse-as-library \
// RUN:   -enable-experimental-feature ObjCDirect %s \
// RUN:   | %FileCheck %s --check-prefix=ISOLATION

import Foundation

// Checking the subclass first walks the superclass's members before the
// superclass's own attributes have been checked.
public class Sub: Base {}

public class Base: NSObject {
  // CHECK-DAG: define {{.*}}@"-[Base foo]D"(ptr %0)
  @objcDirect public func foo() -> Int { 1 }
}

public class C: NSObject {}

extension C {
  // The access modifier makes visitAccessControlAttr ask isObjC() before the
  // @objcDirect attribute is visited.
  // CHECK-DAG: define {{.*}}@"-[C directOnly]D"(ptr %0)
  @objcDirect public func directOnly() -> Int { 1 }
}

// MARK: - Isolation

// In Swift 6 mode, a direct entry point checks its member's isolation, as an
// '@objc' thunk does.
@MainActor public final class Screen: NSObject {
  // ISOLATION-LABEL: define {{.*}}@"-[Screen refresh]D"(
  // ISOLATION: call {{.*}}@"$ss22_checkExpectedExecutor
  // ISOLATION: ret void
  @objcDirect public func refresh() {}

  // ISOLATION-LABEL: define {{.*}}@"-[Screen identifier]D"(
  // ISOLATION-NOT: _checkExpectedExecutor
  // ISOLATION: ret i{{32|64}}
  @objcDirect nonisolated public func identifier() -> Int { 0 }
}

// MARK: - Composing with other attributes

// RUN: %target-swift-frontend -emit-ir -enable-experimental-feature ObjCDirect \
// RUN:   %s | %FileCheck %s --check-prefix=ABSENT

// '@objcDirect' takes precedence over a '@nonobjc' extension, as '@objc' does.
// CHECK-DAG: define {{.*}}@"-[C inNonObjCExtension]D"(ptr %0)
@nonobjc extension C {
  @objcDirect public func inNonObjCExtension() -> Int { 1 }
}

// '@objcMembers' exposes the other members, and leaves the direct one direct.
// CHECK-DAG: define {{.*}}@"-[Members viaMembers]D"(ptr %0)
// CHECK-DAG: @_INSTANCE_METHODS_{{.*}}7Members = {{.*}}@"\01L_selector_data(plainMember)"
// ABSENT-NOT: L_selector_data(viaMembers)
@objcMembers public class Members: NSObject {
  @objcDirect public func viaMembers() -> Int { 1 }
  public func plainMember() {}
}
