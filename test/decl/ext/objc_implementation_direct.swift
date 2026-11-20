// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCImplementation
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: split-file %s %t
// RUN: %target-swift-frontend -typecheck -verify -verify-ignore-unrelated \
// RUN:   -import-objc-header %S/Inputs/objc_implementation_direct.h \
// RUN:   -enable-experimental-feature ObjCImplementation \
// RUN:   -enable-experimental-feature ObjCDirect \
// RUN:   -target %target-stable-abi-triple \
// RUN:   -Xcc -Wno-nullability-completeness %t/feature.swift

// '-verify' does not check groups. This run makes sure that the warning for
// 'exported()' is in the ObjCDirect group.
// RUN: not %target-swift-frontend -typecheck \
// RUN:   -import-objc-header %S/Inputs/objc_implementation_direct.h \
// RUN:   -enable-experimental-feature ObjCImplementation \
// RUN:   -enable-experimental-feature ObjCDirect \
// RUN:   -target %target-stable-abi-triple \
// RUN:   -Xcc -Wno-nullability-completeness -Werror ObjCDirect %t/feature.swift \
// RUN:   2>&1 | %FileCheck %s --check-prefix=GROUP
// GROUP: error: the header exports instance method 'exported()'

// Directness has to match even without the feature, which '@objcDirect' needs.
// RUN: %target-swift-frontend -typecheck -verify -verify-ignore-unrelated \
// RUN:   -import-objc-header %S/Inputs/objc_implementation_direct.h \
// RUN:   -enable-experimental-feature ObjCImplementation \
// RUN:   -target %target-stable-abi-triple \
// RUN:   -Xcc -Wno-nullability-completeness %t/nofeature.swift

//--- feature.swift

import Foundation

@objc @implementation extension DirectImplClass {
  @objcDirect func directMethod() -> Int32 { 0 }

  func plainMethod() {}

  func anotherDirectMethod() -> Int32 { 0 }
  // expected-error@-1 {{should be '@objcDirect'}}

  @objcDirect func anotherPlainMethod() {}
  // expected-error@-1 {{should not be '@objcDirect'}}

  // '@property (direct)' imports as a direct property.
  @objcDirect var directProperty: Int32 { get { 0 } set {} }

  var plainProperty: Int32 { get { 0 } set {} }

  var anotherDirectProperty: Int32 { get { 0 } set {} }
  // expected-error@-1 {{should be '@objcDirect'}}

  @objcDirect var anotherPlainProperty: Int32 { get { 0 } set {} }
  // expected-error@-1 {{should not be '@objcDirect'}}
}

// The header's declaration is the witness, so only the conformance is reported.
@objc @implementation extension DirectImplReader {
  @objcDirect func readValue() -> Int32 { 0 }
}
extension DirectImplReader: DirectImplReadable {}
// expected-error@-1 {{instance method 'readValue()' cannot satisfy a requirement of '@objc' protocol 'DirectImplReadable' because it is a direct method}}

// A direct member's conflict breaks the generated header.
@objc @implementation extension DirectImplClash {
  @objcDirect @objc(other) final func extra() {}
  // expected-error@-1 {{method 'extra()' with Objective-C selector 'other' conflicts with method 'other()' with the same Objective-C selector}}

  // A direct member must be visible to the whole module: no 'private' fix-it.
  @objcDirect func helper() {}
  // expected-error@-1 {{instance method 'helper()' does not match any instance method declared in the headers for 'DirectImplClash'; did you use the instance method's Swift name?}}
  // expected-note@-2 {{add 'final' to define a Swift-only instance method that cannot be overridden}}
}

// '@objcDirect' implies 'final' elsewhere, but here 'final' makes a helper,
// as 'static' does.
@objc @implementation extension DirectImplFinal {
  // expected-error@-1 {{extension for main class interface does not provide all required implementations}}
  // expected-note@-2 {{missing instance method 'freeze()'}}
  // expected-note@-3 {{missing class method 'tick()'}}
  // expected-note@-4 {{add stubs for missing '@implementation' requirements}} {{50-50=\n    @objcDirect @objc(freeze)\n    public func freeze() {\n        <#code#>\n    \}\n\n    @objcDirect @objc(tick)\n    public class func tick() {\n        <#code#>\n    \}\n}}
  @objcDirect final func freeze() {}
  // expected-note@-1 {{'final' makes instance method 'freeze()' a helper, not an implementation of the header's declaration; remove 'final'}} {{15-21=}}
  // expected-error@-2 {{method 'freeze()' with Objective-C selector 'freeze' conflicts with previous declaration with the same Objective-C selector}}
  @objcDirect static func tick() {}
  // expected-note@-1 {{'static' makes static method 'tick()' a helper, not an implementation of the header's declaration; use 'class' instead of 'static'}} {{15-21=class}}
  // expected-error@-2 {{method 'tick()' with Objective-C selector 'tick' conflicts with previous declaration with the same Objective-C selector}}
}

// A direct accessor's symbol is spelled with its selector, so the accessor
// must repeat a header's 'getter=' or 'setter='.
@objc @implementation extension DirectImplRenamed {
  // The new property name renames the getter too, so a fix-it repeats it.
  @objcDirect var isDirty: Bool { get { false } set {} }
  // expected-error@-1 {{selector 'isDirty' for property 'isDirty' not found in header; did you mean 'dirty'?}} {{3-3=@objc(dirty) }} {{35-35=@objc(isDirty) }}

  @objcDirect var isFrozen: Bool { false }
  // expected-error@-1 {{selector 'isFrozen' for property 'isFrozen' not found in header; did you mean 'frozen'?}} {{3-3=@objc(frozen) }} {{34-34={ @objc(isFrozen) get }} {{43-43= }}}

  @objc(open) @objcDirect var isOpen: Bool { get { false } set {} }
  // expected-error@-1 {{the getter of property 'isOpen' has Objective-C selector 'open', but the header declares 'isOpen'; add '@objc(isOpen)' to the getter}} {{46-46=@objc(isOpen) }}

  @objcDirect var limit: Int { get { 0 } set {} }
  // expected-error@-1 {{the setter of property 'limit' has Objective-C selector 'setLimit:', but the header declares 'storeLimit:'; add '@objc(storeLimit:)' to the setter}} {{42-42=@objc(storeLimit:) }}

  @objc(stale) @objcDirect var isStale: Bool = false
  // expected-error@-1 {{the getter of property 'isStale' has Objective-C selector 'stale', but the header declares 'isStale'; make the property computed and add '@objc(isStale)' to the getter}} {{none}}

  @objc(valid) @objcDirect var isValid: Bool { @objc(isValid) get { false } set {} }
}
// The header's Swift name renames the getter too, so a fix-it repeats it.
@objc @implementation extension DirectImplRenamedSwift {
  @objcDirect var dirty: Bool { get { false } set {} }
  // expected-error@-1 {{selector 'dirty' used in header by property with a different name; did you mean 'isDirty'?}} {{19-24=isDirty}} {{3-3=@objc(dirty) }} {{33-33=@objc(isDirty) }}
}

// An implementation exports a direct symbol only if it's 'public'. Only the
// member's 'visibility("default")' counts, not the class's, as in Clang.
@objc @implementation extension DirectImplExported {
  @objcDirect func exported() -> Int32 { 0 }
  // expected-warning@-1 {{the header exports instance method 'exported()' with 'visibility("default")', but unless it's 'public', its direct symbol is exported only under '-enable-testing'}} {{15-15=public }}

  @objcDirect public func exportedPublic() -> Int32 { 0 }

  @objcDirect func classOnly() -> Int32 { 0 }

  @objcDirect var count: Int32 { get { 0 } set {} }
  // expected-warning@-1 {{the header exports property 'count' with 'visibility("default")', but unless it's 'public', its direct symbol is exported only under '-enable-testing'}} {{15-15=public }}

  @objcDirect var total: Int32 { 0 }
  // expected-warning@-1 {{the header exports property 'total' with 'visibility("default")', but unless it's 'public', its direct symbol is exported only under '-enable-testing'}} {{15-15=public }}

  @objcDirect class var live: Int32 { 0 }
  // expected-warning@-1 {{the header exports class property 'live' with 'visibility("default")', but unless it's 'public', its direct symbol is exported only under '-enable-testing'}} {{15-15=public }}
}

// A direct method can't be 'async', but its completion-handler form can.
@objc @implementation extension DirectImplLoader {
  func load() async -> Int { 0 }
  // expected-error@-1 {{instance method 'load()' should be '@objcDirect' to match instance method declared by the header}} {{none}}
  // expected-note@-2 {{implement 'loadWithCompletionHandler:' with an explicit completion-handler parameter}}
}
// The header decides directness, so there's no fix-it to remove the attribute.
@objc @implementation extension DirectImplLoaderMarked {
  @objcDirect func load() async -> Int { 0 }
  // expected-error@-1 {{'@objcDirect' is not supported with 'async' methods}} {{none}}
  // expected-note@-2 {{implement 'loadWithCompletionHandler:' with an explicit completion-handler parameter}}
}
@objc @implementation extension DirectImplLoaderExplicit {
  @objcDirect func load(completionHandler: (@Sendable (Int) -> Void)?) {}
}

// The header can make each accessor direct on its own.
@objc @implementation extension DirectImplAccessors {
  var directGetter: Int32 { get { 0 } set {} }
  // expected-error@-1 {{property 'directGetter' cannot be implemented in Swift because the header makes only its getter direct}}
  // expected-note@-2 {{declare 'directGetter' in a named category implemented in Objective-C}}

  @objcDirect var anotherDirectGetter: Int32 { get { 0 } set {} }
  // expected-error@-1 {{makes only its getter direct}}
  // expected-note@-2 {{in a named category}}

  var directSetter: Int32 { get { 0 } set {} }
  // expected-error@-1 {{makes only its setter direct}}
  // expected-note@-2 {{in a named category}}

  subscript(index: Int) -> Int { get { 0 } set {} }
  // expected-error@-1 {{subscript 'subscript(_:)' cannot be implemented in Swift because the header makes only its getter direct}}
  // expected-note@-2 {{in a named category}}

  var plainSetter: Int32 { get { 0 } set {} }
  // expected-error@-1 {{makes only its getter direct}}
  // expected-note@-2 {{in a named category}}

  @objcDirect var directAccessors: Int32 { get { 0 } set {} }

  var anotherDirectAccessors: Int32 { get { 0 } set {} }
  // expected-error@-1 {{should be '@objcDirect'}}

  @objcDirect var directReadOnly: Int32 { 0 }

  var anotherDirectReadOnly: Int32 { 0 }
  // expected-error@-1 {{should be '@objcDirect'}}

  var plainGetter: Int32 { 0 }

  @objcDirect var anotherPlainGetter: Int32 { 0 }
  // expected-error@-1 {{should not be '@objcDirect'}}
}

// MARK: - Initializers declared direct in Objective-C

// Objective-C code can run 'init(seed:)' on an instance, which skips the
// initialization of its Swift storage.
@objc @implementation extension DirectImplSeedSub {
  // expected-warning@-1 {{Objective-C code can initialize 'DirectImplSeedSub' with direct designated initializer 'init(seed:)' of 'DirectImplSeedBase', which skips the initializers of 'DirectImplSeedSub'}}
  final var tag = 0
}

//--- nofeature.swift

import Foundation

@objc @implementation extension DirectImplClass {
  func directMethod() -> Int32 { 0 }
  // expected-error@-1 {{instance method 'directMethod()' should be '@objcDirect' to match instance method declared by the header}}
  // expected-note@-2 {{'@objcDirect' is an experimental feature; use '-enable-experimental-feature ObjCDirect'}}

  func plainMethod() {}

  func anotherDirectMethod() -> Int32 { 0 }
  // expected-error@-1 {{should be '@objcDirect'}}
  // expected-note@-2 {{'@objcDirect' is an experimental feature}}

  func anotherPlainMethod() {}

  var directProperty: Int32 { get { 0 } set {} }
  // expected-error@-1 {{property 'directProperty' should be '@objcDirect' to match property declared by the header}}
  // expected-note@-2 {{'@objcDirect' is an experimental feature}}

  var plainProperty: Int32 { get { 0 } set {} }

  var anotherDirectProperty: Int32 { get { 0 } set {} }
  // expected-error@-1 {{should be '@objcDirect'}}
  // expected-note@-2 {{'@objcDirect' is an experimental feature}}

  var anotherPlainProperty: Int32 { get { 0 } set {} }
}

@objc @implementation extension DirectImplLoader {
  func load() async -> Int { 0 }
  // expected-error@-1 {{instance method 'load()' should be '@objcDirect' to match instance method declared by the header}}
  // expected-note@-2 {{'@objcDirect' is an experimental feature}}
  // expected-note@-3 {{implement 'loadWithCompletionHandler:' with an explicit completion-handler parameter}}
}
