# Objective-C direct members (ObjCDirect)

## Overview

A direct member (`@objcDirect` in Swift, or `__attribute__((objc_direct))` in an
Objective-C header) is called by its symbol name. It has no method list entry,
so nothing that looks it up at runtime can find it, and it can't be overridden.
This group contains the diagnostics for code that relies on either.

Misusing a member declared in Swift, or one that this module implements with
`@objc @implementation`, is an error in every module. Misusing a member declared
`objc_direct` in an Objective-C header is a warning until the next language
mode, because existing code may already reach it through the runtime. The
diagnostic for a key path through such a property, passed to
`observe(_:options:changeHandler:)` or `publisher(for:options:)`, stays a
warning in every language mode, because an Objective-C setter can send the
change notifications itself. The
warning is on by default in a module that enables the `ObjCDirect` feature, and
off by default in one that doesn't. Enable it with `-Wwarning ObjCDirect`, or
make it an error with `-Werror ObjCDirect`.

The group also has the warning for a direct member that a header exports with
`visibility("default")`, when its `@objc @implementation` isn't `public`.

## Uses that need dynamic dispatch

```swift
// Bar.h: - (NSString *)directMethod __attribute__((objc_direct));
//        @property (direct) NSInteger level;

_ = #selector(Bar.directMethod)            // no method answers the selector
_ = #keyPath(Bar.level)                    // key-value coding can't find its accessors
_ = bar.observe(\.level) { _, _ in }       // key-value observing can't either

@objc protocol Describing { func directMethod() -> String! }
extension Bar: Describing {}               // calls through the protocol fail
```

These diagnostics cover `#selector`, `#keyPath`, a key path literal passed to a
key-value observing or coding API such as `observe(_:options:changeHandler:)`,
`publisher(for:options:)` or `NSSortDescriptor(keyPath:ascending:)`,
witnessing an `@objc` protocol requirement, and `@_dynamicReplacement(for:)`.
A key-value coding API gets no diagnostic for a header's property that
Objective-C implements, because key-value coding can use its instance
variable. A method that sends a change notification itself, such as
`willChangeValue(for:)`, gets no diagnostic for it either.

To resolve these diagnostics, do one of the following:
- Call the member directly rather than through a selector, a key path string or
  a protocol.
- If something has to find it at runtime, keep a member that is not direct for
  that purpose, for example an `@objc` method that calls the direct one.
- To observe changes to a direct property, use something other than key-value
  observing, such as a `didSet` observer, Combine or Observation.

## Direct initializers

Swift can't declare a direct initializer, but an Objective-C header can, and
Swift can call it. A subclass can neither override nor hide a direct
initializer. So a call such as

```objc
Sub *s = [[Sub alloc] initWithValue:5];
```

runs the superclass's initializer on an instance of `Sub`. A designated
initializer does the work itself, so none of `Sub`'s initialization runs: its
stored properties keep their zero-filled memory, and a non-optional reference
reads as `nil`, which is undefined behavior. A convenience initializer
delegates with `self.init` to an initializer `Sub` can override, so `Sub`'s
initialization still runs.

A Swift subclass, or an `@objc @implementation` of a subclass, gets a warning
when an Objective-C ancestor declares a direct designated initializer:

```swift
// Base.h: - (instancetype)initWithValue:(NSInteger)value
//             __attribute__((objc_direct)) NS_DESIGNATED_INITIALIZER;

class Sub: Base { var count = 0 }
// warning: Objective-C code can initialize 'Sub' with direct designated
//          initializer 'init(value:)' of 'Base', which skips the initializers of 'Sub'
```

The warning becomes an error in the next language mode. A direct initializer
that a category declares, on a class whose header marks no designated
initializer, isn't counted. A subclass that declares no stored property and no
designated initializer gets no warning, because it has no initialization to
skip.

If such an initializer is designated, a generated header can't declare a Swift
subclass that declares a stored property or a designated initializer: it
redeclares the initializer, and Clang rejects that
with "cannot override a method that is declared direct by a superclass". Keep
such a subclass out of the header, for example by making it `private` or
`fileprivate`; an app target's header declares `internal` classes too.

`self.init` delegation to a direct initializer imported from Objective-C is a
static call, also through the copy a subclass gets from the importer.
Delegation to a designated one sends a message instead when the instance's
class overrides the initializer, as a Swift subclass's inherited override
does. The static call uses the initializer's symbol in the module's ABI: its
`]D` symbol with `-fobjc-direct-precondition-thunk`, or else the default-ABI
symbol, which links only in the image that defines the initializer.

An `@objc @implementation` can't implement a header's direct initializer.
Declare the initializer in a named category that Objective-C implements, which
keeps its `]D` symbol. Or make it not direct: remove `objc_direct` from it, or
declare it outside its `objc_direct_members` block. A direct class factory
method that Swift imports as an initializer can also become a class method in
Swift, with `NS_SWIFT_NAME`.

To resolve these diagnostics, do one of the following:
- Mark all of the class's designated initializers `NS_DESIGNATED_INITIALIZER`
  in the header and leave the direct one out, so that it is a convenience
  initializer. Or remove `objc_direct` from it.
- If `objc_direct_members` makes a designated initializer direct, declare that
  initializer in a class extension without `objc_direct_members`.
