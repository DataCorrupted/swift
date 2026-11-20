// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

/// Round-trip @objcDirect through a binary module; without the attribute, the
/// conformance still works.

// RUN: %empty-directory(%t)
// RUN: split-file %s %t

/// Library with the attribute, emitted as a binary .swiftmodule.
// RUN: %target-swift-frontend -emit-module -o %t/DirectLib.swiftmodule \
// RUN:   -module-name DirectLib -enable-experimental-feature ObjCDirect \
// RUN:   %t/DirectLib.swift

// RUN: %target-swift-frontend -typecheck -verify \
// RUN:   -I %t -verify-additional-prefix direct- \
// RUN:   -enable-experimental-feature ObjCDirect %t/Client.swift

/// A client without the feature still gets the errors that hold in every
/// module.
// RUN: %target-swift-frontend -typecheck -verify -I %t \
// RUN:   %t/NoFeatureClient.swift

/// Control: the same library with plain @objc.
// RUN: %empty-directory(%t/plain)
// RUN: sed 's/@objcDirect/@objc/' %t/DirectLib.swift > %t/plain/DirectLib.swift
// RUN: %target-swift-frontend -emit-module -o %t/plain/DirectLib.swiftmodule \
// RUN:   -module-name DirectLib %t/plain/DirectLib.swift
// RUN: %target-swift-frontend -typecheck -verify \
// RUN:   -I %t/plain -verify-additional-prefix plain- \
// RUN:   -enable-experimental-feature ObjCDirect %t/Client.swift

/// With '@testable import', the library's internal members are visible too.
// RUN: %empty-directory(%t/testable)
// RUN: %target-swift-frontend -emit-module -o %t/testable/DirectLib.swiftmodule \
// RUN:   -module-name DirectLib -enable-experimental-feature ObjCDirect \
// RUN:   -enable-testing %t/DirectLib.swift
// RUN: %target-swift-frontend -typecheck -verify -I %t/testable -D TESTABLE \
// RUN:   -verify-additional-prefix direct- -verify-additional-prefix testable- \
// RUN:   -enable-experimental-feature ObjCDirect %t/Client.swift

/// A hidden direct member doesn't hide a clash with a member above it.
// RUN: %target-swift-frontend -emit-module -o %t/LayerBase.swiftmodule \
// RUN:   -module-name LayerBase %t/LayerBase.swift
// RUN: %target-swift-frontend -emit-module -o %t/LayerLib.swiftmodule \
// RUN:   -module-name LayerLib -enable-experimental-feature ObjCDirect \
// RUN:   -I %t %t/LayerLib.swift
// RUN: %target-swift-frontend -typecheck -verify -I %t \
// RUN:   -enable-experimental-feature ObjCDirect %t/LayerClient.swift

//--- DirectLib.swift

import Foundation

@objc public protocol Greeter {
  func greet()
}

@objc public class DirectGreeter: NSObject {
  @objcDirect public final func greet() {}
  @objcDirect public final func wave() {}
}

@objc public protocol Counter {
  var count: Int { get }
}

@objc public class DirectCounter: NSObject {
  @objcDirect public var count: Int = 0
  @objcDirect public var pendingTally: Int = 0
}

// The client reuses these selectors.
@objc public class Shared: NSObject {
  @objc public func pub() {}
  @objc func hiddenObjC() {}
  @objcDirect final func hiddenDirect() {}
  @objc private func secretObjC() {}
}

// A client subclass reuses these selectors.
@objc open class Parent: NSObject {
  @objc func hiddenObjC() {}
  @objcDirect final func hiddenDirect() {}
}

// A client without the feature takes this selector.
@objc open class DirectBase: NSObject {
  @objcDirect public func refresh() {}
}

//--- Client.swift

import Foundation
#if TESTABLE
@testable import DirectLib
#else
import DirectLib
#endif

extension DirectGreeter: @retroactive Greeter {}
// expected-direct-error@-1 {{cannot satisfy a requirement of '@objc' protocol 'Greeter' because it is a direct method}}
// expected-direct-note@DirectLib.DirectGreeter.greet:2 {{'greet()' declared here}}
// expected-direct-note@DirectLib.Greeter.greet:2 {{requirement 'greet()' declared here}}

extension DirectCounter: @retroactive Counter {}
// expected-direct-error@-1 {{cannot satisfy a requirement of '@objc' protocol 'Counter' because it is direct}}
// expected-direct-note@DirectLib.DirectCounter.count:2 {{'count' declared here}}
// expected-direct-note@DirectLib.Counter.count:2 {{requirement 'count' declared here}}

// The note on a direct accessor points at its property.
func tallySelector() {
  _ = Selector("pendingTally")
  // expected-direct-warning@-1 {{no method declared with Objective-C selector 'pendingTally'}}
  // expected-direct-note@-2 {{wrap the selector name in parentheses to suppress this warning}}
  // expected-plain-warning@-3 {{use '#selector' instead of explicitly constructing a 'Selector'}}
  // expected-direct-note@DirectLib.DirectCounter.pendingTally:2 {{getter for property 'pendingTally' is direct, so a message with this selector doesn't reach it}}
}

// A direct member clashes with another module's member only if this file can
// see it.
extension Shared {
  @objcDirect func pub() {}
  // expected-error@-1 {{method 'pub()' with Objective-C selector 'pub' conflicts with previous declaration with the same Objective-C selector}}
  // expected-note@DirectLib.Shared.pub:2 {{'pub()' previously declared here}}
  @objcDirect func hiddenObjC() {}
  // expected-testable-error@-1 {{method 'hiddenObjC()' with Objective-C selector 'hiddenObjC' conflicts with previous declaration with the same Objective-C selector}}
  // expected-testable-note@DirectLib.Shared.hiddenObjC:2 {{'hiddenObjC()' previously declared here}}
  @objcDirect func hiddenDirect() {}
  // expected-testable-error@-1 {{method 'hiddenDirect()' with Objective-C selector 'hiddenDirect' conflicts with previous declaration with the same Objective-C selector}}
  // expected-testable-note@DirectLib.Shared.hiddenDirect:2 {{'hiddenDirect()' previously declared here}}
  @objcDirect func secretObjC() {}
}

// The same holds in a subclass.
class Child: Parent {
  @objc(hiddenDirect) func plain() {}
  // expected-plain-error@-1 {{method 'plain()' with Objective-C selector 'hiddenDirect' conflicts with method 'hiddenDirect()' from superclass 'Parent' with the same Objective-C selector}}
  // expected-plain-note@DirectLib.Parent.hiddenDirect:2 {{method 'hiddenDirect()' declared here}}
  // expected-testable-error@-3 {{method 'plain()' with Objective-C selector 'hiddenDirect' conflicts with method 'hiddenDirect()' from superclass 'Parent' with the same Objective-C selector}}
  // expected-testable-note@DirectLib.Parent.hiddenDirect:2 {{method 'hiddenDirect()' declared here}}
  @objc(hiddenObjC) @objcDirect func direct() {}
  // expected-testable-error@-1 {{method 'direct()' with Objective-C selector 'hiddenObjC' conflicts with method 'hiddenObjC()' from superclass 'Parent' with the same Objective-C selector}}
  // expected-testable-note@DirectLib.Parent.hiddenObjC:2 {{method 'hiddenObjC()' declared here}}
}

//--- NoFeatureClient.swift

import Foundation
import DirectLib

func viaAnyObject(_ o: AnyObject) {
  _ = o.wave()
  // expected-error@-1 {{value of type 'AnyObject' has no member 'wave'}}
  // expected-note@DirectLib.DirectGreeter.wave:2 {{instance method 'wave()' is direct, so 'AnyObject' lookup doesn't find it}}
}

// A subclass or extension member can't take a direct method's selector.
class NoFeatureRefresher: DirectBase {
  @objc(refresh) func refreshAll() {}
  // expected-error@-1 {{method 'refreshAll()' with Objective-C selector 'refresh' conflicts with method 'refresh()' from superclass 'DirectBase' with the same Objective-C selector}}
  // expected-note@DirectLib.DirectBase.refresh:2 {{method 'refresh()' declared here}}
}
extension DirectGreeter {
  @objc(wave) func waveAgain() {}
  // expected-error@-1 {{method 'waveAgain()' with Objective-C selector 'wave' conflicts with method 'wave()' with the same Objective-C selector}}
  // expected-note@DirectLib.DirectGreeter.wave:2 {{method 'wave()' declared here}}
}

// The library opted in, so a use that needs the runtime is an error here too.
extension DirectGreeter: @retroactive Greeter {}
// expected-error@-1 {{instance method 'greet()' cannot satisfy a requirement of '@objc' protocol 'Greeter' because it is a direct method}}
// expected-note@DirectLib.DirectGreeter.greet:2 {{'greet()' declared here}}
// expected-note@DirectLib.Greeter.greet:2 {{requirement 'greet()' declared here}}

func runtimeUses(_ c: DirectCounter) {
  _ = #selector(DirectGreeter.greet)
  // expected-error@-1 {{argument of '#selector' refers to instance method 'greet()' that is a direct method}}
  // expected-note@DirectLib.DirectGreeter.greet:2 {{a direct method is not added to its class's Objective-C method list}}
  _ = #keyPath(DirectCounter.count)
  // expected-error@-1 {{argument of '#keyPath' refers to property 'count' that is direct}}
  // expected-note@DirectLib.DirectCounter.count:2 {{key-value coding cannot reach the property}}
  _ = NSSortDescriptor(keyPath: \DirectCounter.count, ascending: true)
  // expected-error@-1 {{passing reference to direct property 'count' to key-value coding API 'init(keyPath:ascending:)' always traps at runtime}}
  _ = c.observe(\.count) { _, _ in }
  // expected-error@-1 {{passing reference to direct property 'count' to KVO method 'observe(_:options:changeHandler:)' always traps at runtime}}
}

//--- LayerBase.swift

import Foundation

open class LayerBase: NSObject {
  @objc func layout() {}
  public override init() {}
}

//--- LayerLib.swift

import Foundation
import LayerBase

open class Layer: LayerBase {
  // No error: LayerBase's 'layout()' is hidden here, and this one is direct.
  @objcDirect func layout() {}
}

//--- LayerClient.swift

import Foundation
import LayerLib

// Layer's hidden 'layout()' is direct, so the clash is with LayerBase's.
class Sublayer: Layer {
  @objc func layout() {}
  // expected-error@-1 {{method 'layout()' with Objective-C selector 'layout' conflicts with method 'layout()' from superclass 'LayerBase' with the same Objective-C selector}}
  // expected-note@LayerBase.LayerBase.layout:2 {{method 'layout()' declared here}}
}
