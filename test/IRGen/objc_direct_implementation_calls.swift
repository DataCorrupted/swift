// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect
// REQUIRES: swift_feature_ObjCImplementation

// Swift calls a direct member it implements with '@objc @implementation'
// through its native entry point. The header's symbol, e.g. '-[Calc triple]',
// is never defined: Swift names the definition '-[Calc triple]D'.

// RUN: %empty-directory(%t)
// RUN: split-file %s %t
// RUN: %target-swift-frontend -emit-ir -module-name M \
// RUN:   -import-objc-header %t/Calc.h \
// RUN:   -enable-experimental-feature ObjCDirect \
// RUN:   -enable-experimental-feature ObjCImplementation \
// RUN:   -target %target-stable-abi-triple %t/impl.swift -o %t/out.ll
// RUN: %FileCheck %s < %t/out.ll
// RUN: %FileCheck %s --check-prefix=ABSENT < %t/out.ll

// RUN: %target-swift-frontend -emit-silgen -module-name M \
// RUN:   -import-objc-header %t/Calc.h \
// RUN:   -enable-experimental-feature ObjCDirect \
// RUN:   -enable-experimental-feature ObjCImplementation \
// RUN:   -target %target-stable-abi-triple \
// RUN:   -primary-file %t/header.swift %t/impl.swift \
// RUN:   | %FileCheck %s --check-prefix=HEADER

// ABSENT-NOT: "\01-[Calc
// ABSENT-NOT: "\01+[Calc

//--- Calc.h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef struct { long a, b, c; } Triple;

@interface Calc : NSObject
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithBase:(long)base __attribute__((objc_direct));
- (Triple)triple __attribute__((objc_direct));
- (NSString *)name __attribute__((objc_direct));
+ (long)make __attribute__((objc_direct));
@property (direct) long count;
- (void)runBlock:(void (^)(void))block __attribute__((objc_direct));
@end

@interface Calc (Extra)
- (long)extra __attribute__((objc_direct));
@end

@protocol Marker
@end

@interface Calc (Marked) <Marker>
- (long)marked __attribute__((objc_direct));
@end

NS_ASSUME_NONNULL_END

//--- impl.swift

import Foundation

@objc @implementation extension Calc {
  @objcDirect var count: Int = 0

  override init() { super.init() }
  @objcDirect convenience init(base: Int) {
    self.init()
    count = base
  }

  @objcDirect func triple() -> Triple { Triple(a: 1, b: 2, c: 3) }
  @objcDirect func name() -> String! { "calc" }
  @objcDirect class func make() -> Int { 42 }
  @objc(runBlock:) @objcDirect
  func run(_ block: @escaping @Sendable () -> Void) { block() }
}

@objc(Extra) @implementation extension Calc {
  @objcDirect func extra() -> Int { 7 }
}

// Direct members leave nothing in 'Extra''s lists, so it's left out, but
// 'Marked' still lists the header's protocol.
// ABSENT-NOT: @"_CATEGORY_Calc_$_Extra"
// CHECK: @"_CATEGORY_Calc_$_Marked" = {{.*}}@"_CATEGORY_PROTOCOLS_Calc_$_Marked"
@objc(Marked) @implementation extension Calc {
  @objcDirect func marked() -> Int { 8 }
}

// CHECK-LABEL: define {{.*}}@"$s1M3useyyF"()
// CHECK: call {{.*}}@"$sSo4CalcC1ME4baseABSi_tcfC"(
// CHECK: call {{.*}}@"$sSo4CalcC1ME6tripleSo6TripleayF"(
// CHECK: call {{.*}}@"$sSo4CalcC1ME5countSivs"(
// CHECK: call {{.*}}@"$sSo4CalcC1ME5countSivg"(
// CHECK: call {{.*}}@"$sSo4CalcC1ME4makeSiyFZ"(
// CHECK: call {{.*}}@"$sSo4CalcC1ME5extraSiyF"(
func use() {
  let c = Calc(base: 1)
  _ = c.triple()
  c.count = 2
  _ = c.count
  _ = Calc.make()
  _ = c.extra()
}

// So does a protocol witness, even 'modify', which has no selector.
// CHECK-LABEL: define {{.*}}@"$sSo4CalcC1M8CountingA2cDP5countSivMTW"(
// CHECK: call {{.*}}@"$sSo4CalcC1ME5countSivM"(
protocol Counting { var count: Int { get set } }
extension Calc: Counting {}

// So do 'super' calls and key paths.
// CHECK-LABEL: define {{.*}}@"$s1M7SubCalcC8viaSuperSiyF"(
// CHECK: call {{.*}}@"$sSo4CalcC1ME5extraSiyF"(
class SubCalc: Calc {
  func viaSuper() -> Int { super.extra() }
}

// CHECK-LABEL: define {{.*}}@"$sSo4CalcC5countSivpABTK"(
// CHECK: call {{.*}}@"$sSo4CalcC1ME5countSivg"(
func viaKeyPath(_ c: Calc) -> Int { c[keyPath: \Calc.count] }

//--- header.swift

import Foundation

// These still call through the header. 'name()' returns 'String!' in Swift.
// HEADER-LABEL: sil hidden [ossa] @$s1M8mismatchySSSo4CalcCF :
// HEADER: function_ref @$sSo4CalcC4nameSSyFTo :
func mismatch(_ c: Calc) -> String { c.name() }

// Code that may be inlined into another module can't see the implementation.
// HEADER-LABEL: sil [serialized] [ossa] @$s1M7inlinedSiyF :
// HEADER: function_ref @$sSo4CalcC4makeSiyFZTo :
@inlinable public func inlined() -> Int { Calc.make() }

// So does a call whose block parameter differs from the header's in
// '@Sendable'.
// HEADER-LABEL: sil hidden [ossa] @$s1M8viaBlockyySo4CalcCF :
// HEADER: function_ref @$sSo4CalcC3runyyyycFTo :
func viaBlock(_ c: Calc) { c.run {} }

// A 'self.init' calls the native entry point, unless the code may be inlined
// into another module, where it sends the message.
// HEADER-LABEL: sil hidden [ossa] @$sSo4CalcC1ME6halvedABSi_tcfC :
// HEADER: function_ref @$sSo4CalcC1ME4baseABSi_tcfc :
// HEADER-LABEL: sil [serialized] [ossa] @$sSo4CalcC1ME7doubledABSi_tcfC :
// HEADER: objc_method {{.*}} #Calc.init!initializer.foreign
extension Calc {
  convenience init(halved: Int) { self.init(base: halved / 2) }
  @inlinable public convenience init(doubled: Int) { self.init(base: doubled * 2) }
}

// MARK: - Visibility, renamed getters, helpers and 'await'

// REQUIRES: concurrency
// RUN: %target-swift-frontend -emit-ir -module-name M \
// RUN:   -import-objc-header %t/Doc.h \
// RUN:   -enable-experimental-feature ObjCDirect \
// RUN:   -enable-experimental-feature ObjCImplementation \
// RUN:   -target %target-swift-5.1-abi-triple \
// RUN:   -emit-objc-header-path %t/M-Swift.h %t/doc.swift -o %t/doc.ll
// RUN: %FileCheck %s --check-prefix=DOC < %t/doc.ll
// RUN: %FileCheck %s --check-prefix=DOC-HEADER < %t/M-Swift.h

//--- Doc.h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface Doc : NSObject
- (long)pageCount __attribute__((objc_direct, visibility("default")));
@property (direct, getter=isDirty) BOOL dirty;
- (void)loadWithCompletionHandler:(void (^)(NSInteger))handler
    __attribute__((objc_direct));
@end

NS_ASSUME_NONNULL_END

//--- doc.swift

import Foundation

@objc @implementation extension Doc {
  // Visibility comes from the Swift member's access, not the header.
  // DOC-DAG: define hidden {{.*}}@"-[Doc pageCount]D"(
  @objcDirect func pageCount() -> Int { 1 }

  // A renamed getter's symbol is spelled with its selector.
  // DOC-DAG: define {{.*}}@"-[Doc isDirty]D"(
  @objc(dirty) @objcDirect
  var isDirty: Bool { @objc(isDirty) get { false } set {} }

  @objcDirect func load(completionHandler: @escaping @Sendable (Int) -> Void) {
    completionHandler(1)
  }

  // A 'final' member is a helper: the generated header prints it in a
  // category, and a 'public' one is exported.
  // DOC-HEADER: @interface Doc (SWIFT_EXTENSION(M))
  // DOC-HEADER-NEXT: - (void)helper SWIFT_OBJC_DIRECT;
  // DOC-HEADER-NEXT: @end
  // DOC-DAG: define void @"-[Doc helper]D"(
  @objcDirect public final func helper() {}
}

// An 'await' call still goes through the header, with a direct call.
// DOC-DAG: call {{.*}}@"{{(\\01)?}}-[Doc loadWithCompletionHandler:]{{(D_thunk)?}}"(
func viaAwait(_ d: Doc) async -> Int { await d.load() }
