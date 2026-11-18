// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)

// FIXME: BEGIN -enable-source-import hackaround
// RUN:  %target-swift-frontend(mock-sdk: -sdk %S/../Inputs/clang-importer-sdk -I %t) -emit-module -o %t %S/../Inputs/clang-importer-sdk/swift-modules/ObjectiveC.swift -disable-objc-attr-requires-foundation-module
// RUN:  %target-swift-frontend(mock-sdk: -sdk %S/../Inputs/clang-importer-sdk -I %t) -emit-module -o %t  %S/../Inputs/clang-importer-sdk/swift-modules/CoreGraphics.swift
// RUN:  %target-swift-frontend(mock-sdk: -sdk %S/../Inputs/clang-importer-sdk -I %t) -emit-module -o %t  %S/../Inputs/clang-importer-sdk/swift-modules/Foundation.swift
// FIXME: END -enable-source-import hackaround

// RUN: %target-swift-frontend(mock-sdk: -sdk %S/../Inputs/clang-importer-sdk -I %t) -emit-module -I %S/Inputs/custom-modules -o %t %s -enable-experimental-feature ObjCDirect -disable-objc-attr-requires-foundation-module
// RUN: %target-swift-frontend(mock-sdk: -sdk %S/../Inputs/clang-importer-sdk -I %t) -parse-as-library %t/objc_direct.swiftmodule -typecheck -enable-experimental-feature ObjCDirect -emit-objc-header-path %t/objc_direct.h -import-objc-header %S/../Inputs/empty.h -disable-objc-attr-requires-foundation-module
// RUN: %FileCheck %s --input-file %t/objc_direct.h

// The header above includes internal declarations, since the module has a
// bridging header. A public header prints an 'internal(set)' property readonly.
// RUN: %target-swift-frontend(mock-sdk: -sdk %S/../Inputs/clang-importer-sdk -I %t) -parse-as-library %t/objc_direct.swiftmodule -typecheck -enable-experimental-feature ObjCDirect -emit-objc-header-path %t/objc_direct-public.h -emit-clang-header-min-access public -import-objc-header %S/../Inputs/empty.h -disable-objc-attr-requires-foundation-module
// RUN: %FileCheck %s --check-prefix=PUBLIC --input-file %t/objc_direct-public.h

import ObjectiveC

// The macros are guarded on __has_attribute so the header stays usable with a
// compiler that lacks objc_direct. A comment names the flag callers need.
// CHECK: // Code that calls a member marked SWIFT_OBJC_DIRECT or
// CHECK-NEXT: // SWIFT_OBJC_DIRECT_PROPERTY must be compiled with
// CHECK-NEXT: // -fobjc-direct-precondition-thunk, or it fails to link with
// CHECK-NEXT: // undefined symbols such as -[Class selector].
// CHECK-NEXT: # if __has_attribute(objc_direct)
// CHECK-NEXT: #  define SWIFT_OBJC_DIRECT __attribute__((objc_direct))
// CHECK-NEXT: # else
// CHECK-NEXT: #  define SWIFT_OBJC_DIRECT
// CHECK-NEXT: # endif

// A property's attribute is spelled 'direct', so it needs a macro of its own.
// CHECK: # if __has_attribute(objc_direct)
// CHECK-NEXT: #  define SWIFT_OBJC_DIRECT_PROPERTY direct{{$}}
// CHECK-NEXT: # else
// CHECK-NEXT: #  define SWIFT_OBJC_DIRECT_PROPERTY
// CHECK-NEXT: # endif

// The header sorts declarations by name, so 'Cache' comes first.
// CHECK-LABEL: @interface Cache
// CHECK-NEXT: - (nonnull instancetype)initWithCapacity:(NSInteger)capacity OBJC_DESIGNATED_INITIALIZER SWIFT_OBJC_DIRECT;
// CHECK-NEXT: @property (nonatomic, readonly, SWIFT_OBJC_DIRECT_PROPERTY) NSInteger hits;
// A class property's accessors are printed as class methods too.
// CHECK-NEXT: SWIFT_CLASS_PROPERTY(@property (nonatomic, class, strong, SWIFT_OBJC_DIRECT_PROPERTY) Cache * _Nonnull shared;)
// CHECK-NEXT: + (Cache * _Nonnull)shared SWIFT_WARN_UNUSED_RESULT SWIFT_OBJC_DIRECT;
// CHECK-NEXT: + (void)setShared:(Cache * _Nonnull)value SWIFT_OBJC_DIRECT;
// CHECK-NEXT: @property (nonatomic, readonly, getter=isFull, SWIFT_OBJC_DIRECT_PROPERTY) BOOL full;
// CHECK-NEXT: - (NSObject * _Nullable)objectForKeyedSubscript:(NSObject * _Nonnull)key SWIFT_WARN_UNUSED_RESULT SWIFT_OBJC_DIRECT;
// A property prints readonly in a header that leaves out its setter.
// CHECK-NEXT: @property (nonatomic, readonly, SWIFT_OBJC_DIRECT_PROPERTY) NSInteger misses;
// CHECK-NEXT: @property (nonatomic, SWIFT_OBJC_DIRECT_PROPERTY) NSInteger size;
// PUBLIC-LABEL: @interface Cache
// PUBLIC: @property (nonatomic, readonly, SWIFT_OBJC_DIRECT_PROPERTY) NSInteger misses;
// PUBLIC-NEXT: @property (nonatomic, readonly, SWIFT_OBJC_DIRECT_PROPERTY) NSInteger size;
public final class Cache: NSObject {
  @objcDirect public init(capacity: Int) { super.init() }
  @objcDirect public var hits: Int { 0 }
  @objcDirect public static var shared = Cache(capacity: 1)
  @objcDirect public var full: Bool { @objc(isFull) get { false } }
  @objcDirect public subscript(key: NSObject) -> NSObject? { nil }
  @objcDirect public private(set) var misses = 0
  @objcDirect public internal(set) var size = 0
}

// CHECK-LABEL: @interface DirectMethodClass
// CHECK: - (NSInteger)directMethod SWIFT_WARN_UNUSED_RESULT SWIFT_OBJC_DIRECT;
// CHECK-NOT: SWIFT_OBJC_DIRECT
// CHECK: - (void)normalMethod;
// CHECK: @end
public class DirectMethodClass: NSObject {
  @objcDirect public final func directMethod() -> Int { return 42 }
  @objc public func normalMethod() {}
}

// CHECK-LABEL: @interface DirectStorageClass
// CHECK-DAG: @property (nonatomic, SWIFT_OBJC_DIRECT_PROPERTY){{.*}}directProperty;
// A subscript needs no new spelling: its accessors are printed as methods.
// CHECK-DAG: - (NSInteger)objectAtIndexedSubscript:{{.*}}SWIFT_OBJC_DIRECT;
// CHECK-DAG: @property (nonatomic){{.*}}normalProperty;
// CHECK: @end
public class DirectStorageClass: NSObject {
  @objcDirect public var directProperty: Int = 0
  @objcDirect public subscript(i: Int) -> Int { i }
  @objc public var normalProperty: Int = 0
}

// An extension's members are printed in a category.
// CHECK-LABEL: @interface NSObject (SWIFT_EXTENSION(objc_direct))
// CHECK-NEXT: - (NSInteger)directTag SWIFT_WARN_UNUSED_RESULT SWIFT_OBJC_DIRECT;
// CHECK-NEXT: @end
extension NSObject {
  @objcDirect public func directTag() -> Int { 0 }
}
