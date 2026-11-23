// REQUIRES: objc_interop, OS=macosx
// REQUIRES: swift_feature_ObjCDirect

// The link step is itself a check: Swift and Clang must agree on the symbol.

// RUN: %empty-directory(%t)
// RUN: split-file %s %t

// Build the Swift library and its generated header.
// RUN: %target-build-swift -enable-experimental-feature ObjCDirect \
// RUN:   -emit-library -emit-objc-header -emit-objc-header-path %t/Mod-Swift.h \
// RUN:   -module-name Mod %t/Mod.swift -o %t/libMod.dylib

// The header must carry the attribute, otherwise clang would emit an ordinary
// msgSend to a selector that is no longer in the class metadata.
// RUN: %FileCheck %s -check-prefix=HEADER < %t/Mod-Swift.h

// The header still parses where Clang lacks objc_direct and the macros expand
// to nothing.
// RUN: %target-clang -fobjc-arc -fsyntax-only -DSWIFT_OBJC_DIRECT= \
// RUN:   -DSWIFT_OBJC_DIRECT_PROPERTY= -I %t %t/use.m

// The public direct symbol is exported from the library.
// RUN: %llvm-nm -gU %t/libMod.dylib | %FileCheck %s -check-prefix=DYLIB

// The direct selector is gone from the binary's ObjC metadata, while a normal
// @objc selector is still there.
// RUN: strings %t/libMod.dylib | %FileCheck %s -check-prefix=SELECTORS

// Compile the ObjC client to assembly and check how the call is dispatched.
// RUN: %target-clang -target arm64-apple-macosx13.0 -fobjc-arc \
// RUN:   -fobjc-direct-precondition-thunk -I %t -S -o - %t/use.m \
// RUN:   | %FileCheck %s -check-prefix=ASM

// Compile and link the client. Undefined-symbol agreement is checked by ld.
// RUN: %target-clang -fobjc-arc -fobjc-direct-precondition-thunk -I %t \
// RUN:   -c -o %t/use.o %t/use.m
// RUN: %llvm-nm -u %t/use.o | %FileCheck %s -check-prefix=CLIENT
// RUN: %target-clang %t/use.o %t/libMod.dylib -lobjc -framework Foundation -o %t/a.out

// test/Interpreter/objc_direct_objc_callers.swift runs such clients, a nil
// receiver included.

// MARK: Subclasses of a class with a direct designated initializer

// Clang rejects a redeclaration of a direct initializer, so the header has
// none in a subclass with no stored property and no designated initializer.
// RUN: %target-swift-frontend -typecheck -enable-experimental-feature ObjCDirect \
// RUN:   -import-objc-header %t/Base.h -emit-objc-header-path %t/Plain-Swift.h \
// RUN:   %t/plain.swift
// RUN: %FileCheck %s -check-prefix=PLAIN < %t/Plain-Swift.h
// RUN: %target-clang -fobjc-arc -fsyntax-only -I %t %t/plain.m
// RUN: %target-swift-frontend -typecheck -enable-experimental-feature ObjCDirect \
// RUN:   -import-objc-header %t/Base.h -emit-objc-header-path %t/Storage-Swift.h \
// RUN:   %t/storage.swift
// RUN: not %target-clang -fobjc-arc -fsyntax-only -I %t %t/storage.m 2>&1 \
// RUN:   | %FileCheck %s -check-prefix=STORAGE

// PLAIN-LABEL: @interface Plain : Base
// PLAIN-NEXT: - (nonnull instancetype)init OBJC_DESIGNATED_INITIALIZER;
// PLAIN-NEXT: @end
// PLAIN-LABEL: @interface PlainLeaf : Plain
// PLAIN-NEXT: - (nonnull instancetype)init OBJC_DESIGNATED_INITIALIZER;
// PLAIN-NEXT: @end

// STORAGE: Storage-Swift.h:{{[0-9]+}}:{{[0-9]+}}: error: cannot override a method that is declared direct by a superclass
// STORAGE-NEXT: - (nonnull instancetype)initWithSeed:(NSInteger)seed OBJC_DESIGNATED_INITIALIZER;
// STORAGE: 1 error generated.

// HEADER: - (NSInteger)returnOne SWIFT_WARN_UNUSED_RESULT SWIFT_OBJC_DIRECT;
// HEADER: - (void)normalMethod;
// HEADER: SWIFT_CLASS_PROPERTY(@property (nonatomic, class, SWIFT_OBJC_DIRECT_PROPERTY) NSInteger shared;)

// DYLIB: T {{_?}}-[Direct returnOne]D

// SELECTORS-NOT: {{^}}returnOne{{$}}
// SELECTORS: {{^}}normalMethod{{$}}

// The client calls the exported symbol through a local thunk, not objc_msgSend.
// CLIENT: {{_?}}-[Direct returnOne]D

// The call site branches to the caller-side thunk rather than objc_msgSend.
// ASM: bl "_-[Direct returnOne]D_thunk"

// The thunk nil-checks self (cbz) and tail-calls the implementation (b).
// ASM-LABEL: "_-[Direct returnOne]D_thunk":
// ASM: cbz
// ASM: b "_-[Direct returnOne]D"

//--- Mod.swift
import Foundation

public class Direct: NSObject {
  @objcDirect public final func returnOne() -> Int { return 1 }
  @objc public func normalMethod() {}
  @objcDirect public static var shared: Int = 0
}

//--- use.m
#import "Mod-Swift.h"
#import <stdio.h>

int main() {
  Direct *d = [[Direct alloc] init];
  printf("%ld\n", (long)[d returnOne]);

  // A nil receiver goes through the caller-side thunk, which returns zero.
  Direct *maybeNil = nil;
  printf("%ld\n", (long)[maybeNil returnOne]);
  return 0;
}

//--- Base.h
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface Base : NSObject
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct))
    NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_DESIGNATED_INITIALIZER;
@end
NS_ASSUME_NONNULL_END

//--- plain.swift
import Foundation

class Plain: Base {}
class PlainLeaf: Plain {}

//--- storage.swift
import Foundation

class WithStorage: Base { var count = 0 }

//--- plain.m
#import "Base.h"
#import "Plain-Swift.h"

//--- storage.m
#import "Base.h"
#import "Storage-Swift.h"
