// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: split-file %s %t
// RUN: %target-swift-frontend -typecheck -verify \
// RUN:   -enable-experimental-feature ObjCDirect \
// RUN:   -import-objc-header %t/Gauge.h -verify-additional-file %t/Gauge.h \
// RUN:   %t/main.swift
// RUN: %target-swift-frontend -emit-module -module-name Lib -o %t \
// RUN:   -enable-experimental-feature ObjCDirect %t/Lib.swift
// RUN: %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -import-objc-header %t/Gauge.h %t/client.swift \
// RUN:   -verify-additional-prefix default-
// RUN: %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -import-objc-header %t/Gauge.h %t/client.swift \
// RUN:   -Wwarning ObjCDirect -verify-additional-prefix warn-
// RUN: %if swift7 %{ %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -import-objc-header %t/Gauge.h %t/client.swift -swift-version 7 \
// RUN:   -Wwarning ObjCDirect -verify-additional-prefix warn- %}

//--- Gauge.h

#import <Foundation/Foundation.h>

@interface Gauge : NSObject
@property (direct) NSInteger level; // expected-note {{key-value coding cannot find them}}
@end

// main.swift implements this one in Swift.
@interface Meter : NSObject
@property (direct) NSInteger level; // expected-note {{key-value coding cannot reach the property}}
@end

// Every accessor is direct, though the property isn't declared 'direct'.
@interface Dial : NSObject
@property NSInteger level; // expected-note {{key-value coding cannot find them}}
- (NSInteger)level __attribute__((objc_direct));
- (void)setLevel:(NSInteger)level __attribute__((objc_direct));
@end

//--- main.swift

import Foundation

final class Child: NSObject {
  @objc dynamic var value = 0
}

final class Model: NSObject {
  @objcDirect var count = 0
  @objcDirect var child = Child()
  @objc dynamic var observable = 0
  @objc var plain = 0
}

func observeModel(_ m: Model, _ g: Gauge, _ d: Dial) {
  _ = m.observe(\.count, options: [.new]) { _, _ in }
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime, because a key path through a direct property has no key-value coding string}}

  // A direct property anywhere in the path takes the string away.
  _ = m.observe(\.child.value, options: [.new]) { _, _ in }
  // expected-error@-1 {{passing reference to direct property 'child' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime}}

  // A header's direct property keeps the string, and its Objective-C setter can
  // send the notifications itself. So it gets a warning.
  _ = g.observe(\.level, options: [.new]) { _, _ in }
  // expected-warning@-1 {{observation of direct property 'level' with KVO method 'observe(_:options:changeHandler:)' gets change notifications only if its setter sends them}}
  _ = d.observe(\.level, options: [.new]) { _, _ in }
  // expected-warning@-1 {{observation of direct property 'level' with KVO method 'observe(_:options:changeHandler:)' gets change notifications only if its setter sends them}}

  _ = m.observe(\.observable, options: [.new]) { _, _ in }
}

@_semantics("keypath.mustBeValidForKVO")
func watch<T, V>(_ object: T, _ keyPath: KeyPath<T, V>) {}

func viaSemanticsAttribute(_ m: Model) {
  watch(m, \.count)
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'watch' always traps at runtime}}
}

func nested(_ m: Model, _ tokens: inout [NSKeyValueObservation]) {
  tokens.append(m.observe(\.count, options: [.new]) { _, _ in })
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime}}
  m.observe(\.count) { _, _ in }.invalidate()
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime}}
  let later = {
    print("observing")
    _ = m.observe(\.count) { _, _ in }
    // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime}}
  }
  later()

  _ = m.observe((\.count)) { _, _ in }
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime}}
  _ = m.observe(\.count as KeyPath<Model, Int>) { _, _ in }
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime}}
}

// The non-'@objc dynamic' warning keeps the reach it always had: a call
// outside any other call, with a bare key path literal.
func legacyWarningReach(_ m: Model, _ tokens: inout [NSKeyValueObservation]) {
  _ = m.observe(\.plain) { _, _ in }
  // expected-warning@-1 {{passing reference to non-'@objc dynamic' property 'plain' to KVO method 'observe(_:options:changeHandler:)' may lead to unexpected behavior or runtime trap}}
  tokens.append(m.observe(\.plain) { _, _ in })
  m.observe(\.plain) { _, _ in }.invalidate()
  _ = m.observe((\.plain)) { _, _ in }
}

// Only the direct property is diagnosed: these APIs don't need KVO compliance.
func keyPathStringAPIs(_ m: Model) {
  _ = NSSortDescriptor(keyPath: \Model.count, ascending: true)
  // expected-error@-1 {{passing reference to direct property 'count' to key-value coding API 'init(keyPath:ascending:)' always traps at runtime}}
  _ = NSExpression(forKeyPath: \Model.count)
  // expected-error@-1 {{passing reference to direct property 'count' to key-value coding API 'init(forKeyPath:)' always traps at runtime}}
  _ = m.publisher(for: \.count)
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'publisher(for:options:)' always traps at runtime}}
  m.willChangeValue(for: \.count)
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'willChangeValue(for:)' always traps at runtime}}

  _ = NSSortDescriptor(keyPath: \Model.observable, ascending: true)
  _ = m.publisher(for: \.observable)
}

// An imported direct property keeps its string, and key-value coding reaches
// its instance variable, unless this module implements it.
func importedKeyPathStringAPIs() {
  _ = NSSortDescriptor(keyPath: \Gauge.level, ascending: true)
  _ = NSExpression(forKeyPath: \Gauge.level)

  _ = NSSortDescriptor(keyPath: \Meter.level, ascending: true)
  // expected-error@-1 {{passing reference to direct property 'level' to key-value coding API 'init(keyPath:ascending:)' does not work at runtime, because key-value coding cannot find its accessors}}
  _ = NSExpression(forKeyPath: \Meter.level)
  // expected-error@-1 {{passing reference to direct property 'level' to key-value coding API 'init(forKeyPath:)' does not work at runtime}}

  // A notification that the code sends itself needs only the string.
  Gauge().willChangeValue(for: \.level)
  Gauge().didChangeValue(for: \.level)
  Meter().willChangeValue(for: \.level)
  // expected-error@-1 {{passing reference to direct property 'level' to KVO method 'willChangeValue(for:)' does not work at runtime, because key-value coding cannot find its accessors}}
}

@objc @implementation extension Meter {
  @objcDirect var level: Int = 0
}

// '#keyPath' rejects an imported direct property too, because its string
// usually goes to KVO. For one that this module implements, it's an error.
func importedKeyPaths() {
  _ = #keyPath(Gauge.level)
  // expected-warning@-1 {{argument of '#keyPath' refers to property 'level' that is direct}}
  _ = #keyPath(Meter.level)
  // expected-error@-1 {{argument of '#keyPath' refers to property 'level' that is direct}}
  _ = #keyPath(Dial.level)
  // expected-warning@-1 {{argument of '#keyPath' refers to property 'level' that is direct}}
}

// Not diagnosed, so a mistake here shows only at run time: a key path held in
// a variable, an API the check doesn't cover, and string keys.
func uncheckedUses(_ m: Model) {
  let keyPath = \Model.count
  _ = m.observe(keyPath, options: [.new]) { _, _ in }
  _ = NSSortDescriptor(keyPath: keyPath, ascending: true)
  _ = SortDescriptor(\Model.count)
  _ = m.value(forKey: "count")
  _ = NSPredicate(format: "count > 1")
}

//--- Lib.swift

import Foundation

public final class LibModel: NSObject {
  @objcDirect public var count = 0
}

//--- client.swift

import Foundation
import Lib

// The library opted in, so a key path through its direct property is an error
// even without the feature.
func observeLibrary(_ m: LibModel) {
  _ = m.observe(\.count, options: [.new]) { _, _ in }
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime, because a key path through a direct property has no key-value coding string}}
}

// An imported one gets a warning in every language mode.
func observeImported(_ g: Gauge) {
  _ = g.observe(\.level, options: [.new]) { _, _ in }
  // expected-warn-warning@-1 {{observation of direct property 'level' with KVO method 'observe(_:options:changeHandler:)' gets change notifications only if its setter sends them}}
  _ = g.publisher(for: \.level)
  // expected-warn-warning@-1 {{observation of direct property 'level' with KVO method 'publisher(for:options:)' gets change notifications only if its setter sends them}}
}
