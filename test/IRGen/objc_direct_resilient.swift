// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// Clients call a direct member's native entry point statically, so in a
// resilient class it keeps the member's visibility, and the TBD agrees.

// RUN: %empty-directory(%t)
// RUN: %target-swift-frontend -emit-ir -enable-library-evolution \
// RUN:   -module-name Lib -package-name P -enable-experimental-feature ObjCDirect \
// RUN:   -validate-tbd-against-ir=all -emit-tbd -emit-tbd-path %t/Lib.tbd \
// RUN:   -tbd-install_name Lib %s | %FileCheck %s
// RUN: %llvm-nm %t/Lib.tbd | %FileCheck %s --check-prefix=TBD

// RUN: %target-swift-frontend -emit-ir -enable-library-evolution \
// RUN:   -module-name Lib -package-name P -enable-experimental-feature ObjCDirect \
// RUN:   -enable-testing -validate-tbd-against-ir=all -emit-tbd \
// RUN:   -emit-tbd-path %t/LibTesting.tbd -tbd-install_name Lib %s -o /dev/null
// RUN: %llvm-nm %t/LibTesting.tbd > %t/LibTesting.txt
// RUN: %FileCheck %s --check-prefix=TESTING-TBD < %t/LibTesting.txt
// RUN: %FileCheck %s --check-prefix=TESTING-TBD-ABSENT < %t/LibTesting.txt

import Foundation

public class R: NSObject {
  // CHECK-DAG: define swiftcc {{i32|i64}} @"$s3Lib1RC1mSiyF"(
  @objcDirect public func m() -> Int { 1 }

  // CHECK-DAG: define swiftcc {{i32|i64}} @"$s3Lib1RC1xSivg"(
  @objcDirect public var x: Int { 2 }

  // _modify has no selector, so the TBD must not get a '-[R ]D' for it.
  // TBD-NOT: -[R ]D
  // TESTING-TBD-ABSENT-NOT: -[R ]D
  @objcDirect public var a = 0
  @objcDirect public var b = 0
}

// TBD-NOT: -[S {{pkg|inlinable|hidden|setCount:|secret|setSecret:|filePrivate|setFilePrivate:}}]D
// TBD-NOT: -[{{PackageClass|InternalClass}} f]D
// TESTING-TBD-DAG: -[S pkg]D
// TESTING-TBD-DAG: -[S inlinable]D
// TESTING-TBD-DAG: -[S hidden]D
// TESTING-TBD-DAG: -[S setCount:]D
// TESTING-TBD-DAG: -[PackageClass f]D
// TESTING-TBD-DAG: -[InternalClass f]D
// TESTING-TBD-DAG: -[S secret]D
// TESTING-TBD-DAG: -[S filePrivate]D
// TESTING-TBD-ABSENT-NOT: -[S {{setSecret:|setFilePrivate:}}]D
public class S: NSObject {
  @objcDirect package func pkg() {}
  @objcDirect @usableFromInline internal func inlinable() {}
  @objcDirect internal func hidden() {}
  @objcDirect public package(set) var count = 0
  @objcDirect internal private(set) var secret = 0
  @objcDirect internal fileprivate(set) var filePrivate = 0
}
package class PackageClass: NSObject {
  @objcDirect public func f() {}
}
class InternalClass: NSObject {
  @objcDirect public func f() {}
}
