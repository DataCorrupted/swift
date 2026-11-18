// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: split-file %s %t
// RUN: %target-swift-frontend -emit-module -o %t/Lib.swiftmodule \
// RUN:   -module-name Lib -enable-experimental-feature ObjCDirect %t/Lib.swift

// RUN: %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -import-objc-header %S/../Inputs/objc_direct.h %t/main.swift \
// RUN:   -verify-additional-file %t/PartlyDirect.h

// Uses of members declared 'objc_direct' in a header are warnings in the
// ObjCDirect group, which the feature turns on. '-Werror ObjCDirect' makes them
// errors with or without the feature, and so does the next language mode.
// RUN: %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -import-objc-header %S/../Inputs/objc_direct.h %t/warnings.swift \
// RUN:   -enable-experimental-feature ObjCDirect -verify-ignore-unrelated
// RUN: %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -import-objc-header %S/../Inputs/objc_direct.h %t/main.swift \
// RUN:   -enable-experimental-feature ObjCDirect -Werror ObjCDirect \
// RUN:   -verify-additional-prefix enabled- -verify-ignore-unrelated
// RUN: %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -import-objc-header %S/../Inputs/objc_direct.h %t/main.swift \
// RUN:   -Werror ObjCDirect -verify-additional-prefix enabled- \
// RUN:   -verify-ignore-unrelated
// RUN: %if swift7 %{ %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -import-objc-header %S/../Inputs/objc_direct.h %t/main.swift \
// RUN:   -swift-version 7 -verify-additional-prefix enabled- \
// RUN:   -verify-ignore-unrelated %}

//--- Lib.swift

import Foundation

@objc public class C: NSObject {
  @objcDirect public final func f() {}
  @objcDirect public var q: Int = 0
}

//--- module.modulemap

module PartlyDirect {
  header "PartlyDirect.h"
}

//--- PartlyDirect.h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface PDWidget : NSObject
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithLevel:(NSInteger)level __attribute__((objc_direct));
// Only the getter is direct.
@property (nonatomic) NSInteger level;
- (NSInteger)level __attribute__((objc_direct));
// Only the setter is direct.
@property (nonatomic) NSInteger limit;
- (void)setLimit:(NSInteger)limit __attribute__((objc_direct));
// The property is direct, but the setter is plain.
@property (nonatomic, direct) NSInteger depth;
// expected-note@-1 {{property 'depth' is direct, so 'AnyObject' lookup doesn't find it}}
- (void)setDepth:(NSInteger)depth;
- (NSInteger)widgetPeek __attribute__((objc_direct));
// expected-note@-1 {{instance method 'widgetPeek()' is direct, so 'AnyObject' lookup doesn't find it}}
@property (readonly) NSInteger widgetSpareCapacity;
// expected-note@-1 {{property 'widgetSpareCapacity' is direct, so 'AnyObject' lookup doesn't find it}}
- (NSInteger)widgetSpareCapacity __attribute__((objc_direct));
@end

// No designated initializers marked, so the direct one is designated.
@interface PDSeed : NSObject
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct));
@end
@interface PDSeedKid : PDSeed
@end

@interface PDPlain : NSObject
@end
@interface PDPlain (Seeding)
- (instancetype)initWithPlainSeed:(NSInteger)seed __attribute__((objc_direct));
@end
NS_ASSUME_NONNULL_END

//--- warnings.swift

import Foundation

func warnings() {
  _ = #selector(Bar.directMethod)
  // expected-warning@-1 {{argument of '#selector' refers to instance method 'directMethod()' that is a direct method}}
  _ = #keyPath(Bar.directProperty)
  // expected-warning@-1 {{argument of '#keyPath' refers to property 'directProperty' that is direct}}
}

class WarnedChild: Bar {}
// expected-warning@-1 {{Objective-C code can initialize 'WarnedChild' with direct designated initializer 'init(value:)' of 'Bar', which skips the initializers of 'WarnedChild'}}

//--- main.swift

import Foundation
import Lib
import PartlyDirect

func nameOnlyUses(_ bar: Bar) {
  _ = NSStringFromSelector(#selector(getter: Bar.directProperty))
  // expected-enabled-error@-1 {{whose accessors are direct}}
  _ = NSStringFromSelector(#selector(Bar.directMethod))
  // expected-enabled-error@-1 {{that is a direct method}}
}

func selectorReferences() -> [Selector] {
  return [
    #selector(Bar.directMethod),
    // expected-enabled-error@-1 {{that is a direct method}}
    #selector(Bar.directClassMethod),
    // expected-enabled-error@-1 {{that is a direct method}}
    #selector(getter: Bar.directProperty),
    // expected-enabled-error@-1 {{whose accessors are direct}}
  ]
}

// objc_direct_members category.
func fromDirectMembersCategory() {
  _ = #selector(Bar.directMethod2)
  // expected-enabled-error@-1 {{that is a direct method}}
  _ = #selector(getter: Bar.directProperty2)
  // expected-enabled-error@-1 {{whose accessors are direct}}
}

func keyPaths() -> [String] {
  return [
    #keyPath(Bar.directProperty),
    // expected-enabled-error@-1 {{that is direct}}
    #keyPath(Bar.directProperty2),
    // expected-enabled-error@-1 {{that is direct}}
  ]
}

@objc protocol RequiresMethod {
  func directMethod() -> String! // expected-enabled-note {{requirement 'directMethod()' declared here}}
}
@objc protocol HasOptionalMethod {
  @objc optional func directMethod2() -> String! // expected-enabled-note {{requirement 'directMethod2()' declared here}}
}
@objc protocol RequiresProperty {
  var directProperty: Int32 { get } // expected-enabled-note {{requirement 'directProperty' declared here}}
}

extension Bar: RequiresMethod {}
// expected-enabled-error@-1 {{instance method 'directMethod()' cannot satisfy a requirement of '@objc' protocol 'RequiresMethod' because it is a direct method}}
extension Bar: HasOptionalMethod {}
// expected-enabled-error@-1 {{instance method 'directMethod2()' cannot satisfy a requirement of '@objc' protocol 'HasOptionalMethod' because it is a direct method}}
extension Bar: RequiresProperty {}
// expected-enabled-error@-1 {{property 'directProperty' cannot satisfy a requirement of '@objc' protocol 'RequiresProperty' because it is direct}}

// Every call to a direct method bypasses the replacement.
extension Bar {
  @_dynamicReplacement(for: directMethod()) func replaceDirect() -> String! { nil }
  // expected-enabled-error@-1 {{instance method 'directMethod()' cannot be dynamically replaced because it is a direct method}}
}
extension PDWidget {
  @_dynamicReplacement(for: init(level:)) convenience init(replacing level: Int) { self.init() }
  // expected-enabled-error@-1 {{initializer 'init(level:)' cannot be dynamically replaced because it is a direct initializer}}

  // A plain property with one direct accessor is not direct.
  @_dynamicReplacement(for: level) var newLevel: Int { get { 0 } set {} }
  @_dynamicReplacement(for: limit) var newLimit: Int { 0 }
}

// AnyObject lookup skips a property that the header marks direct, also with a
// plain setter.
func anyObjectUses(_ object: AnyObject) {
  _ = object.depth // expected-error {{value of type 'AnyObject' has no member 'depth'}}
  // It skips a direct method too, and a property whose accessors are all direct.
  _ = object.widgetPeek() // expected-error {{value of type 'AnyObject' has no member 'widgetPeek'}}
  _ = object.widgetSpareCapacity // expected-error {{value of type 'AnyObject' has no member 'widgetSpareCapacity'}}
}

// A Swift '@objcDirect' member of another module, whose misuse is an error
// even without the feature.
func libraryUses() {
  _ = #selector(C.f)
  // expected-error@-1 {{argument of '#selector' refers to instance method 'f()' that is a direct method}}
  // expected-note@Lib.C.f:2 {{a direct method is not added to its class's Objective-C method list}}
  _ = #keyPath(C.q)
  // expected-error@-1 {{argument of '#keyPath' refers to property 'q' that is direct}}
  // expected-note@Lib.C.q:2 {{key-value coding cannot reach the property}}
}

// MARK: Initializers declared direct in Objective-C

// Objective-C code can run 'init(value:)' on an instance of a subclass, e.g.
// through a factory method, which skips the subclass's initializers.
class BarChild: Bar {}
// expected-enabled-error@-1 {{Objective-C code can initialize 'BarChild' with direct designated initializer 'init(value:)' of 'Bar', which skips the initializers of 'BarChild'}}
class SeedGrandchild: PDSeedKid {}
// expected-enabled-error@-1 {{Objective-C code can initialize 'SeedGrandchild' with direct designated initializer 'init(seed:)' of 'PDSeed', which skips the initializers of 'SeedGrandchild'}}
// A category's initializer doesn't count, though Swift imports it as designated.
class PlainChild: PDPlain {}

