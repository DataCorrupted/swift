// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: split-file %s %t

// RUN: %target-swift-frontend -typecheck -verify -import-objc-header %t/Widget.h \
// RUN:   -verify-additional-file %t/Widget.h -verify-additional-prefix impl- \
// RUN:   %t/main.swift -enable-experimental-feature ObjCDirect

// ObjC code can run Base's direct designated initializer on a subclass, which
// skips the subclass's initializers. With the feature, that's a warning.
// RUN: %target-swift-frontend -typecheck -verify -import-objc-header %t/Widget.h \
// RUN:   -verify-additional-file %t/Widget.h %t/subclass.swift \
// RUN:   -enable-experimental-feature ObjCDirect \
// RUN:   -verify-additional-prefix feature- -verify-ignore-unrelated
// RUN: %target-swift-frontend -typecheck -verify -import-objc-header %t/Widget.h \
// RUN:   %t/subclass.swift

// A subclass of a base whose '@objc @implementation' is in the same module.
// RUN: %target-swift-frontend -typecheck -verify \
// RUN:   -import-objc-header %t/ImplBase.h -verify-additional-file %t/ImplBase.h \
// RUN:   %t/implbase.swift -enable-experimental-feature ObjCDirect

//--- Widget.h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface Widget : NSObject
- (instancetype)initWithSize:(NSInteger)size NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
- (instancetype)initWithName:(NSString *)name __attribute__((objc_direct));
// expected-impl-note@-1 {{declare 'init(name:)' in a named category implemented in Objective-C, or remove 'objc_direct' from it in the header}}
- (instancetype)initWithNick:(NSString *)nick __attribute__((objc_direct));
// expected-impl-note@-1 {{declare 'init(nick:)' in a named category implemented in Objective-C, or remove 'objc_direct' from it in the header}}
- (instancetype)initWithAlias:(NSString *)alias;
+ (instancetype)widgetWithColor:(NSInteger)color __attribute__((objc_direct));
// expected-impl-note@-1 {{declare 'init(color:)' in a named category implemented in Objective-C, remove 'objc_direct' from it in the header, or use 'NS_SWIFT_NAME' to import it as a class method}}
@end

// A missing direct initializer gets no stub.
@interface Token : NSObject
- (instancetype)initWithTag:(NSInteger)tag __attribute__((objc_direct));
// expected-impl-note@-1 {{declare 'init(tag:)' in a named category implemented in Objective-C, or remove 'objc_direct' from it in the header}}
- (void)reset __attribute__((objc_direct));
@end

__attribute__((objc_direct_members))
@interface Knob : NSObject
- (instancetype)initWithTurns:(NSInteger)turns;
// expected-impl-note@-1 {{declare 'init(turns:)' in a named category implemented in Objective-C, or outside the 'objc_direct_members' block}}
+ (instancetype)knobWithStep:(NSInteger)step;
// expected-impl-note@-1 {{declare 'init(step:)' in a named category implemented in Objective-C, or outside the 'objc_direct_members' block, or use 'NS_SWIFT_NAME' to import it as a class method}}
@end

__attribute__((objc_direct_members))
@interface Widget (Dial)
- (instancetype)initWithClicks:(NSInteger)clicks;
// expected-impl-note@-1 {{declare 'init(clicks:)' in a named category implemented in Objective-C, or outside the 'objc_direct_members' block}}
@end

// With no designated initializers marked, every initializer is one.
@interface Gadget : NSObject
- (instancetype)initWithTag:(NSInteger)tag __attribute__((objc_direct));
// expected-feature-note@-1 {{'Gadget' marks no designated initializers, so 'init(tag:)' is one; mark the designated ones 'NS_DESIGNATED_INITIALIZER', which can't be direct, and leave this one out}}
@end

// 'objc_direct_members' makes the designated initializer direct too.
__attribute__((objc_direct_members))
@interface Sprocket : NSObject
- (instancetype)initWithSize:(NSInteger)size NS_DESIGNATED_INITIALIZER;
// expected-feature-note@-1 {{'objc_direct_members' makes 'init(size:)' direct; declare the designated initializers of 'Sprocket' in a class extension without 'objc_direct_members'}}
- (instancetype)init NS_UNAVAILABLE;
@end

@interface Base : NSObject
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct))
    NS_DESIGNATED_INITIALIZER;
// expected-feature-note@-2 3 {{remove 'NS_DESIGNATED_INITIALIZER' from 'init(seed:)'; 'Base' needs a designated initializer that isn't direct}}
- (instancetype)init NS_DESIGNATED_INITIALIZER;
// Runs '[self initWithSeed:]'.
- (instancetype)initWithCount:(NSInteger)count;
@end

// Gets Base's initializers as convenience initializers.
@interface TaggedMid : Base
- (instancetype)initWithTag:(NSInteger)tag NS_DESIGNATED_INITIALIZER;
@end

@interface ImplSub : Base
@end
NS_ASSUME_NONNULL_END

//--- main.swift

import Foundation

@objc @implementation extension Widget {
  init(size: Int) { super.init() }

  convenience init(name: String) { self.init(size: name.count) }
  // expected-error@-1 {{initializer 'init(name:)' cannot be implemented in Swift because the header makes it direct}}

  // '@objcDirect' adds no second error.
  @objcDirect convenience init(nick: String) { self.init(size: nick.count) }
  // expected-error@-1 {{initializer 'init(nick:)' cannot be implemented in Swift because the header makes it direct}}

  // The header's 'initWithAlias:' isn't direct. The header exposes it, so the
  // fix-it only removes the attribute.
  @objcDirect convenience init(alias: String) { self.init(size: alias.count) }
  // expected-error@-1 {{'@objcDirect' cannot be applied to an initializer}} {{3-15=}}

  // A class factory that Swift imports as an initializer.
  @objc(widgetWithColor:) convenience init(color: Int) { self.init(size: color) }
  // expected-error@-1 {{initializer 'init(color:)' cannot be implemented in Swift because the header makes it direct}}
}

// A direct member's stub is '@objcDirect' and 'public'.
@objc @implementation extension Token {}
// expected-error@-1 {{extension for main class interface does not provide all required implementations}}
// expected-note@-2 {{missing initializer 'init(tag:)'}}
// expected-note@-3 {{missing instance method 'reset()'}}
// expected-note@-4 {{add stub for missing '@implementation' requirement}} {{40-40=\n    @objcDirect @objc(reset)\n    public func reset() {\n        <#code#>\n    \}\n}}

@objc @implementation extension Knob {
  convenience init(turns: Int) { self.init() }
  // expected-error@-1 {{initializer 'init(turns:)' cannot be implemented in Swift because the header makes it direct}}

  @objc(knobWithStep:) convenience init(step: Int) { self.init() }
  // expected-error@-1 {{initializer 'init(step:)' cannot be implemented in Swift because the header makes it direct}}
}

@objc(Dial) @implementation extension Widget {
  convenience init(clicks: Int) { self.init(size: clicks) }
  // expected-error@-1 {{initializer 'init(clicks:)' cannot be implemented in Swift because the header makes it direct}}
}

//--- subclass.swift

import Foundation

// A direct convenience initializer skips nothing.
class WidgetChild: Widget { var count = 0 }

class Sub: Base {
  // expected-feature-warning@-1 {{Objective-C code can initialize 'Sub' with direct designated initializer 'init(seed:)' of 'Base', which skips the initializers of 'Sub'}}
  var helper = NSObject()
}
// A subclass that declares no stored property and no designated initializer
// has no initialization to skip, also if its superclass has some.
class Plain: Base {}
class SubChild: Sub {}
class TaggedLeaf: TaggedMid { var count = 0 }
// expected-feature-warning@-1 {{Objective-C code can initialize 'TaggedLeaf' with direct designated initializer 'init(seed:)' of 'Base', which skips the initializers of 'TaggedLeaf'}}
class GadgetChild: Gadget { var count = 0 }
// expected-feature-warning@-1 {{Objective-C code can initialize 'GadgetChild' with direct designated initializer 'init(tag:)' of 'Gadget', which skips the initializers of 'GadgetChild'}}
class SprocketChild: Sprocket { var count = 0 }
// expected-feature-warning@-1 {{Objective-C code can initialize 'SprocketChild' with direct designated initializer 'init(size:)' of 'Sprocket', which skips the initializers of 'SprocketChild'}}

extension Base {
  convenience init(double seed: Int) { self.init(seed: seed * 2) }
}

func use() {
  _ = Sub(seed: 1)
  _ = Sub(count: 1)
  _ = Sub(double: 1)
  _ = TaggedLeaf(seed: 1)
}

@objc @implementation extension ImplSub {
  // expected-feature-warning@-1 {{Objective-C code can initialize 'ImplSub' with direct designated initializer 'init(seed:)' of 'Base', which skips the initializers of 'ImplSub'}}
  final var count = 0
}

//--- ImplBase.h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface ImplBase : NSObject
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct))
    NS_DESIGNATED_INITIALIZER;
// expected-note@-2 {{remove 'NS_DESIGNATED_INITIALIZER' from 'init(seed:)'; 'ImplBase' needs a designated initializer that isn't direct}}
// expected-note@-3 {{declare 'init(seed:)' in a named category implemented in Objective-C, or remove 'objc_direct' from it in the header}}
- (instancetype)init NS_UNAVAILABLE;
@end

@interface ImplBaseSub : ImplBase
@end
NS_ASSUME_NONNULL_END

//--- implbase.swift

import Foundation

@objc @implementation extension ImplBase {
  init(seed: Int) { super.init() }
  // expected-error@-1 {{initializer 'init(seed:)' cannot be implemented in Swift because the header makes it direct}}
}

// The warning reads the header's declaration, not the implementation.
class ImplBaseChild: ImplBase { var count = 0 }
// expected-warning@-1 {{Objective-C code can initialize 'ImplBaseChild' with direct designated initializer 'init(seed:)' of 'ImplBase', which skips the initializers of 'ImplBaseChild'}}

// An implementation with no stored property and no designated initializer has
// no initialization to skip.
@objc @implementation extension ImplBaseSub {}
