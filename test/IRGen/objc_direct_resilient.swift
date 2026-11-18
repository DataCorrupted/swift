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

// Control: with plain '@objc', R and F get the symbols that TBD-NOT rules out.
// RUN: sed 's/@objcDirect/@objc/' %s > %t/Plain.swift
// RUN: %target-swift-frontend -emit-ir -enable-library-evolution \
// RUN:   -module-name Lib -package-name P -emit-tbd -emit-tbd-path %t/Plain.tbd \
// RUN:   -tbd-install_name Lib %t/Plain.swift -o /dev/null
// RUN: %llvm-nm %t/Plain.tbd | %FileCheck %s --check-prefix=PLAIN-TBD

// RUN: %target-swift-frontend -emit-ir -enable-library-evolution \
// RUN:   -module-name Lib -package-name P -enable-experimental-feature ObjCDirect \
// RUN:   -enable-testing -validate-tbd-against-ir=all -emit-tbd \
// RUN:   -emit-tbd-path %t/LibTesting.tbd -tbd-install_name Lib %s -o /dev/null
// RUN: %llvm-nm %t/LibTesting.tbd > %t/LibTesting.txt
// RUN: %FileCheck %s --check-prefix=TESTING-TBD < %t/LibTesting.txt
// RUN: %FileCheck %s --check-prefix=TESTING-TBD-ABSENT < %t/LibTesting.txt

import Foundation

// A direct member takes no vtable entry, so library evolution gives it no
// dispatch thunk (Tj) or method descriptor (Tq). Every member R declares is
// direct, so R has no method lookup function (Mu) either.
// TBD-NOT: $s3Lib1RC1mSiyFTj
// TBD-NOT: $s3Lib1RC1mSiyFTq
// TBD-NOT: $s3Lib1RCMu
// PLAIN-TBD-DAG: $s3Lib1RC1mSiyFTj
// PLAIN-TBD-DAG: $s3Lib1RC1mSiyFTq
// PLAIN-TBD-DAG: $s3Lib1RCMu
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

// A designated initializer has a vtable entry even in a final class. Making
// it direct drops its allocating entry point's Tj and Tq, and F's Mu, since F
// has no other vtable entry.
// TBD-NOT: $s3Lib1FC1vACSi_tcfCTj
// TBD-NOT: $s3Lib1FC1vACSi_tcfCTq
// TBD-NOT: $s3Lib1FCMu
// PLAIN-TBD-DAG: $s3Lib1FC1vACSi_tcfCTj
// PLAIN-TBD-DAG: $s3Lib1FC1vACSi_tcfCTq
// PLAIN-TBD-DAG: $s3Lib1FCMu
public final class F: NSObject {
  @objcDirect public init(v: Int) { super.init() }
}

// MARK: - The same Swift symbols as '@objc final'

// For Swift clients, '@objcDirect' has the ABI effect of 'final'. Control:
// '@objc final', or plain '@objc' on an initializer, which can't be 'final'.
// RUN: sed -E -e 's/@objcDirect (.*)(func|var|subscript)/@objc \1final \2/' \
// RUN:   -e 's/@objcDirect/@objc/' %s > %t/Final.swift
// RUN: %target-swift-frontend -emit-ir -enable-library-evolution \
// RUN:   -module-name Lib -package-name P -emit-tbd -emit-tbd-path %t/Final.tbd \
// RUN:   -tbd-install_name Lib %t/Final.swift -o /dev/null

// The Swift symbols differ only in F's Tj, Tq and Mu, described above.
// RUN: %llvm-nm %t/Lib.tbd | grep '\$s3Lib' > %t/Lib.syms
// RUN: %llvm-nm %t/Final.tbd | grep '\$s3Lib' \
// RUN:   | grep -v -e '\$s3Lib1FC1vACSi_tcfCT[jq]' -e '\$s3Lib1FCMu' > %t/Final.syms
// RUN: diff %t/Lib.syms %t/Final.syms

// Kinds has the member kinds that R lacks.
public class Kinds: NSObject {
  @objcDirect public subscript(i: Int) -> Int { get { i } set {} }
  @objcDirect public class func make() -> Int { 2 }
  @objcDirect public convenience init(twice: Int) { self.init() }
}
