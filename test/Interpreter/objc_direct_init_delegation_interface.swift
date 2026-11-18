// REQUIRES: executable_test
// REQUIRES: objc_interop

// A library built with Clang's precondition-thunk ABI alone ships an interface
// that records no flag. A client's own flag decides which symbol a 'self.init'
// that it inlines calls.

// RUN: %empty-directory(%t)
// RUN: split-file %s %t
// RUN: %target-clang -fobjc-arc -fobjc-direct-precondition-thunk -I %t/objc \
// RUN:   -c %t/objc/Gizmo.m -o %t/Gizmo.o
// RUN: %target-build-swift %t/InitKit.swift %t/Gizmo.o -emit-library \
// RUN:   -module-name InitKit -swift-version 5 -enable-library-evolution \
// RUN:   -I %t/objc -Xcc -fobjc-direct-precondition-thunk \
// RUN:   -Xlinker -install_name \
// RUN:   -Xlinker @executable_path/%target-library-name(InitKit) \
// RUN:   -o %t/%target-library-name(InitKit) \
// RUN:   -emit-module-path %t/binary/InitKit.swiftmodule \
// RUN:   -emit-module-interface-path %t/interface/InitKit.swiftinterface

// A client with the flag rebuilds the interface in a fresh module cache and
// inlines the delegations at -O, which call the initializers directly.
// RUN: %target-build-swift -O %t/client.swift -module-cache-path %t/mc \
// RUN:   -I %t/interface -I %t/objc -Xcc -fobjc-direct-precondition-thunk \
// RUN:   -L %t -lInitKit -o %t/a.out
// RUN: %target-codesign %t/a.out
// RUN: %target-run %t/a.out %t/%target-library-name(InitKit) | %FileCheck %s
// RUN: %target-swift-frontend -emit-ir -O %t/client.swift \
// RUN:   -module-cache-path %t/mc-ir -I %t/interface -I %t/objc \
// RUN:   -Xcc -fobjc-direct-precondition-thunk \
// RUN:   | %FileCheck %s --check-prefix=IR

// A client without the flag calls the hidden symbols of Clang's old ABI, e.g.
// '\01-[Gizmo initWithSize:]', but the library defines only the 'D' symbols,
// so the client fails to link.
// RUN: %target-swift-frontend -emit-ir -O %t/client.swift \
// RUN:   -module-cache-path %t/mc-noflag -I %t/interface -I %t/objc \
// RUN:   | %FileCheck %s --check-prefix=NOFLAG \
// RUN:     --implicit-check-not='@"-[Gizmo'
// RUN: not %target-build-swift -O %t/client.swift \
// RUN:   -module-cache-path %t/mc-noflag -I %t/interface -I %t/objc \
// RUN:   -L %t -lInitKit -o %t/b.out 2>&1 \
// RUN:   | %FileCheck %s --check-prefix=NOFLAG-LINK

//--- objc/module.modulemap

module GizmoObjC {
  header "Gizmo.h"
  export *
}

//--- objc/Gizmo.h

#import <Foundation/Foundation.h>

#define GZ_EXPORT __attribute__((visibility("default")))

NS_ASSUME_NONNULL_BEGIN

GZ_EXPORT
@interface Gizmo : NSObject
@property (nonatomic, readonly) NSInteger size;
- (instancetype)initWithSize:(NSInteger)size
    NS_DESIGNATED_INITIALIZER __attribute__((objc_direct)) GZ_EXPORT;
- (instancetype)init NS_UNAVAILABLE;
- (instancetype)initWithTag:(NSInteger)tag
    __attribute__((objc_direct)) GZ_EXPORT;
+ (Gizmo *)gizmoWithCount:(NSInteger)count
    __attribute__((objc_direct)) GZ_EXPORT;
@end

// Declares no initializers, so it inherits Gizmo's.
GZ_EXPORT
@interface GizmoKid : Gizmo
@end

NS_ASSUME_NONNULL_END

//--- objc/Gizmo.m

#import "Gizmo.h"

@implementation Gizmo
- (instancetype)initWithSize:(NSInteger)size {
  if ((self = [super init]))
    _size = size;
  return self;
}
- (instancetype)initWithTag:(NSInteger)tag {
  return [self initWithSize:tag];
}
+ (Gizmo *)gizmoWithCount:(NSInteger)count {
  return [[self alloc] initWithSize:count];
}
@end

@implementation GizmoKid
@end

//--- InitKit.swift

import Foundation
@_exported import GizmoObjC

extension Gizmo {
  // To a direct designated initializer.
  @inlinable public convenience init(halfSize: Int) {
    self.init(size: halfSize / 2)
  }

  // To a direct convenience initializer.
  @inlinable public convenience init(doubleTag: Int) {
    self.init(tag: doubleTag * 2)
  }

  // To a direct factory initializer.
  @inlinable public convenience init(halfCount: Int) {
    self.init(count: halfCount / 2)
  }
}

extension GizmoKid {
  // To the copy of 'init(size:)' that GizmoKid inherits.
  @inlinable public convenience init(kidHalfSize: Int) {
    self.init(size: kidHalfSize / 2)
  }
}

//--- client.swift

import InitKit

print("size", Gizmo(halfSize: 84).size)
// CHECK: size 42
print("size", Gizmo(doubleTag: 21).size)
// CHECK: size 42
print("size", Gizmo(halfCount: 84).size)
// CHECK: size 42

// An Objective-C subclass without an override gets the direct call, as in
// Objective-C, also through the copy of 'init(size:)' that it inherits.
print("size", GizmoKid(halfSize: 84).size)
// CHECK: size 42
print("size", GizmoKid(kidHalfSize: 84).size)
// CHECK: size 42

// IR-DAG: call {{.*}} @"-[Gizmo initWithSize:]D{{(_thunk)?}}"(
// IR-DAG: call {{.*}} @"-[Gizmo initWithTag:]D{{(_thunk)?}}"(
// IR-DAG: call {{.*}} @"+[Gizmo gizmoWithCount:]D{{(_thunk)?}}"(

// NOFLAG-DAG: call {{.*}} @"\01-[Gizmo initWithSize:]"(
// NOFLAG-DAG: call {{.*}} @"\01-[Gizmo initWithTag:]"(
// NOFLAG-DAG: call {{.*}} @"\01+[Gizmo gizmoWithCount:]"(

// NOFLAG-LINK: Undefined symbols
// NOFLAG-LINK: "-[Gizmo
