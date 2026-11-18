// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: split-file %s %t
// RUN: %target-swift-emit-silgen -enable-experimental-feature ObjCDirect \
// RUN:   %t/swift.swift | %FileCheck %s
// RUN: %target-swift-emit-silgen -enable-experimental-feature ObjCDirect \
// RUN:   -import-objc-header %t/Codec.h %t/imported.swift \
// RUN:   | %FileCheck %s --check-prefix=IMPORTED
// The calls are the same without the feature and the flag.
// RUN: %target-swift-emit-silgen -import-objc-header %t/Codec.h \
// RUN:   %t/imported.swift | %FileCheck %s --check-prefix=IMPORTED

// IRGen calls Clang's symbol for each one: with the feature, the precondition
// thunk, and without it, the hidden '\01-[C sel]'.
// RUN: %target-swift-emit-ir -enable-experimental-feature ObjCDirect \
// RUN:   -import-objc-header %t/Codec.h %t/imported.swift \
// RUN:   | %FileCheck %s --check-prefix=IR
// RUN: %target-swift-emit-ir -import-objc-header %t/Codec.h \
// RUN:   %t/imported.swift | %FileCheck %s --check-prefix=IR-OLDABI

//--- swift.swift

import Foundation

final class DelegatingInit: NSObject {
  var v: Int
  @objcDirect init(value: Int) { v = value; super.init() }
  override convenience init() { self.init(value: 7) }
  @objcDirect convenience init(twice: Int) { self.init(value: twice * 2) }
}

// CHECK-LABEL: sil {{.*}}DelegatingInitCACycfc :
// CHECK-NOT: objc_method
// CHECK: function_ref @{{.*}}DelegatingInitC5valueACSi_tcfc
// CHECK-NOT: objc_method
// CHECK: } // end sil function

// CHECK-LABEL: sil {{.*}}DelegatingInitC5twiceACSi_tcfc :
// CHECK-NOT: objc_method
// CHECK: function_ref @{{.*}}DelegatingInitC5valueACSi_tcfc
// CHECK-NOT: objc_method
// CHECK: } // end sil function

// In a non-final class, delegation to another direct initializer is static,
// and to a designated one it dispatches, so a subclass's override runs.
class OpenDelegating: NSObject {
  var v: Int
  init(value: Int) { v = value; super.init() }
  @objcDirect convenience init(twice: Int) { self.init(value: twice * 2) }
  @objcDirect convenience init(quad: Int) { self.init(twice: quad * 2) }
}

// CHECK-LABEL: sil {{.*}}OpenDelegatingC5twiceACSi_tcfc :
// CHECK: class_method {{.*}}, #OpenDelegating.init!allocator
// CHECK: } // end sil function

// CHECK-LABEL: sil {{.*}}OpenDelegatingC4quadACSi_tcfc :
// CHECK-NOT: objc_method
// CHECK: function_ref @{{.*}}OpenDelegatingC5twiceACSi_tcfc
// CHECK-NOT: objc_method
// CHECK: } // end sil function

//--- Codec.h

#import <Foundation/Foundation.h>

// With no designated initializers marked, this one is designated.
@interface OCodec : NSObject
- (instancetype)initWithSeparator:(NSString *)separator
    __attribute__((objc_direct));
@end

@interface OConv : NSObject
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithSeparator:(NSString *)separator
    __attribute__((objc_direct));
// A factory initializer, since it returns 'OConv *', not 'instancetype'.
+ (OConv *)convWithWidth:(NSInteger)width __attribute__((objc_direct));
@end

// Each gets a convenience copy of its superclass's initWithSeparator:.
@interface OCodecKid : OCodec
- (instancetype)initWithTag:(NSInteger)tag NS_DESIGNATED_INITIALIZER;
@end

@interface OConvKid : OConv
- (instancetype)initWithTag:(NSInteger)tag NS_DESIGNATED_INITIALIZER;
@end

@interface OGauge : NSObject
@property (direct) NSInteger level;
@end

//--- imported.swift

import Foundation

extension OCodec {
  convenience init(tab: ()) { self.init(separator: "\t") }
}

extension OConv {
  convenience init(tab: ()) { self.init(separator: "\t") }
}

extension OCodecKid {
  convenience init(kidTab: ()) { self.init(separator: "\t") }
}

extension OConvKid {
  convenience init(kidTab: ()) { self.init(separator: "\t") }
}

extension OConv {
  convenience init(halfWidth: Int) { self.init(width: halfWidth / 2) }
}

// Each 'self.init' sends the message in SIL.
// IMPORTED-LABEL: // OCodec.init(tab:)
// IMPORTED-NOT: tcfcTo
// IMPORTED: objc_method {{.*}} #OCodec.init!initializer.foreign
// IMPORTED-NOT: cmp_eq_RawPointer
// IMPORTED: } // end sil function
// IMPORTED-LABEL: // OConv.init(tab:)
// IMPORTED-NOT: tcfcTo
// IMPORTED: objc_method {{.*}} #OConv.init!initializer.foreign
// IMPORTED: } // end sil function
// IMPORTED-LABEL: // OCodecKid.init(kidTab:)
// IMPORTED: objc_method {{.*}} #OCodecKid.init!initializer.foreign
// IMPORTED: } // end sil function
// IMPORTED-LABEL: // OConvKid.init(kidTab:)
// IMPORTED-NOT: tcfcTo
// IMPORTED: objc_method {{.*}} #OConvKid.init!initializer.foreign
// IMPORTED: } // end sil function
// IMPORTED-LABEL: // OConv.init(halfWidth:)
// IMPORTED: objc_method {{.*}} #OConv.init!allocator.foreign
// IMPORTED: } // end sil function

// A designated one is a static call unless 'self' is an instance of a
// subclass that overrides it, such as a Swift subclass, which gets the
// message. An override is an implementation that 'OCodec' doesn't also
// get, so one from an NSObject category doesn't count.
// IR-LABEL: define {{.*}} @"$sSo6OCodecC{{.*}}3tab{{.*}}tcfC"(
// IR: call ptr @"-[OCodec initWithSeparator:]D_thunk_dispatch"(
// IR: ret
// IR-LABEL: define internal ptr @"-[OCodec initWithSeparator:]D_thunk_dispatch"(
// IR-SAME: ptr {{.*}}[[SELF:%[0-9]+]], ptr {{.*}}[[SEPARATOR:%[0-9]+]])
// IR: [[DYNAMIC_CLASS:%.*]] = call ptr @object_getClass(ptr [[SELF]])
// IR: [[EXACT:%.*]] = icmp eq ptr [[DYNAMIC_CLASS]], [[CLASS:%.*]]
// IR: br i1 [[EXACT]], label %exact, label %lookup
// IR: lookup:
// IR-NEXT: [[SELECTOR:%.*]] = load ptr, ptr @"{{.*}}L_selector(initWithSeparator:)"
// IR-NEXT: [[FOUND:%.*]] = call ptr @class_getMethodImplementation(ptr [[DYNAMIC_CLASS]], ptr [[SELECTOR]])
// IR-NEXT: [[INHERITED:%.*]] = call ptr @class_getMethodImplementation(ptr [[CLASS]], ptr [[SELECTOR]])
// IR-NEXT: [[SAME:%.*]] = icmp eq ptr [[FOUND]], [[INHERITED]]
// IR-NEXT: br i1 [[SAME]], label %exact, label %message
// IR: exact:
// IR-NEXT: call ptr @"-[OCodec initWithSeparator:]D_thunk"(ptr {{.*}}[[SELF]], ptr {{.*}}[[SEPARATOR]])
// IR: message:
// IR-NEXT: call ptr @objc_msgSend(ptr {{.*}}[[SELF]], ptr [[SELECTOR]], ptr {{.*}}[[SEPARATOR]])

// A convenience one is a static call.
// IR-LABEL: define {{.*}} @"$sSo5OConvC{{.*}}3tab{{.*}}tcfC"(
// IR: call ptr @"-[OConv initWithSeparator:]D_thunk"(

// The copy of a designated one checks for an override the same way.
// IR-LABEL: define {{.*}} @"$sSo9OCodecKidC{{.*}}tcfC"(
// IR: call ptr @"-[OCodec initWithSeparator:]D_thunk_dispatch"(

// The copy of a convenience one is static, like the original.
// IR-LABEL: define {{.*}} @"$sSo8OConvKidC{{.*}}tcfC"(
// IR: call ptr @"-[OConv initWithSeparator:]D_thunk"(

// So is a factory, a class method.
// IR-LABEL: define {{.*}} @"$sSo5OConvC{{.*}}9halfWidth{{.*}}tcfC"(
// IR: call ptr @"+[OConv convWithWidth:]D_thunk"(

// Without the flag, the calls are the same, through the hidden symbols.
// IR-OLDABI-LABEL: define {{.*}} @"$sSo6OCodecC{{.*}}3tab{{.*}}tcfC"(
// IR-OLDABI: call ptr @"\01-[OCodec initWithSeparator:]_dispatch"(
// IR-OLDABI-LABEL: define {{.*}} @"$sSo5OConvC{{.*}}3tab{{.*}}tcfC"(
// IR-OLDABI: call ptr @"\01-[OConv initWithSeparator:]"(
// IR-OLDABI-LABEL: define {{.*}} @"$sSo9OCodecKidC{{.*}}tcfC"(
// IR-OLDABI: call ptr @"\01-[OCodec initWithSeparator:]_dispatch"(
// IR-OLDABI-LABEL: define {{.*}} @"$sSo8OConvKidC{{.*}}tcfC"(
// IR-OLDABI: call ptr @"\01-[OConv initWithSeparator:]"(
// IR-OLDABI-LABEL: define {{.*}} @"$sSo5OConvC{{.*}}9halfWidth{{.*}}tcfC"(
// IR-OLDABI: call ptr @"\01+[OConv convWithWidth:]"(

// An imported direct property keeps its key-value coding string, with or
// without the feature, because key-value coding reaches its instance variable.
// IMPORTED-LABEL: // gaugeLevel()
// IMPORTED: keypath ${{.*}}, (objc "level"; root $OGauge;
// IMPORTED: } // end sil function
func gaugeLevel() -> AnyKeyPath { \OGauge.level }
