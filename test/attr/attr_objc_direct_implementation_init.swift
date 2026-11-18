// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: split-file %s %t

// RUN: %target-swift-frontend -typecheck -verify -import-objc-header %t/Widget.h \
// RUN:   -verify-additional-file %t/Widget.h -I %t \
// RUN:   -verify-additional-file %t/Seeds.h %t/main.swift \
// RUN:   -enable-experimental-feature ObjCDirect

// In Swift 5 mode, 'self' has type 'Self', which changes how 'self.init' looks.
// RUN: %target-swift-frontend -typecheck -verify -import-objc-header %t/Widget.h \
// RUN:   -verify-additional-file %t/Widget.h -I %t \
// RUN:   -verify-additional-file %t/Seeds.h %t/main.swift \
// RUN:   -enable-experimental-feature ObjCDirect -swift-version 5

// Objective-C code can run Base's direct designated initializer on an instance
// of a subclass, which skips the subclass's initializers. With the feature,
// that's a warning.
// RUN: %target-swift-frontend -typecheck -verify -import-objc-header %t/Widget.h \
// RUN:   %t/subclass.swift -enable-experimental-feature ObjCDirect \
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
- (instancetype)initWithNick:(NSString *)nick __attribute__((objc_direct));
- (instancetype)initWithRawName:(NSString *)name __attribute__((objc_direct));
- (instancetype)initWithCount:(NSInteger)count __attribute__((objc_direct));
- (instancetype)initWithEither:(NSInteger)either __attribute__((objc_direct));
- (instancetype)initWithAlias:(NSString *)alias __attribute__((objc_direct));
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct))
    NS_DESIGNATED_INITIALIZER;
// expected-note@-2 {{remove 'NS_DESIGNATED_INITIALIZER' from 'init(seed:)'; 'Widget' needs a designated initializer that isn't direct}}
- (instancetype)initWithOtherSeed:(NSInteger)seed __attribute__((objc_direct));
@end

// With no designated initializers marked, every initializer is one, a
// category's too.
@interface Gadget : NSObject
- (instancetype)initWithTag:(NSInteger)tag __attribute__((objc_direct));
// expected-note@-1 {{'Gadget' marks no designated initializers, so 'init(tag:)' is one; mark the designated ones 'NS_DESIGNATED_INITIALIZER', which can't be direct, and leave this one out}}
@end
@interface Gadget (Named)
- (instancetype)initWithLabel:(NSString *)label __attribute__((objc_direct));
// expected-note@-1 {{'Gadget' marks no designated initializers, so 'init(label:)' is one}}
@end

// 'objc_direct_members' makes the designated initializer direct too, or,
// with none marked, every initializer.
__attribute__((objc_direct_members))
@interface Sprocket : NSObject
- (instancetype)initWithSize:(NSInteger)size NS_DESIGNATED_INITIALIZER;
// expected-note@-1 {{'objc_direct_members' makes 'init(size:)' direct; declare the designated initializers of 'Sprocket' in a class extension without 'objc_direct_members'}}
- (instancetype)init NS_UNAVAILABLE;
@end
__attribute__((objc_direct_members))
@interface Doohickey : NSObject
- (instancetype)initWithSize:(NSInteger)size;
// expected-note@-1 {{'objc_direct_members' makes 'init(size:)' direct; declare the designated initializers of 'Doohickey' in a class extension without 'objc_direct_members'}}
@end

@interface Base : NSObject
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct))
    NS_DESIGNATED_INITIALIZER;
// expected-note@-2 2 {{remove 'NS_DESIGNATED_INITIALIZER' from 'init(seed:)'; 'Base' needs a designated initializer that isn't direct}}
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

//--- module.modulemap

module Seeds {
  header "Seeds.h"
}

//--- Seeds.h

#import <Foundation/Foundation.h>

@interface Seeded : NSObject
- (instancetype)init NS_DESIGNATED_INITIALIZER;
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct))
    NS_DESIGNATED_INITIALIZER;
// expected-note@-2 {{remove 'NS_DESIGNATED_INITIALIZER' from 'init(seed:)'; 'Seeded' needs a designated initializer that isn't direct}}
@end

//--- main.swift

import Foundation
import Seeds

// Clang can't see an initializer a Swift extension adds.
extension NSObject {
  @objc convenience init(alias: String) { self.init() }
  // expected-note@-1 {{overridden declaration is here}}
}

@objc @implementation extension Widget {
  init(size: Int) { super.init() }

  private init(raw: Int) { super.init() }
  // expected-note@-1 2 {{'init(raw:)' isn't in the header, so a subclass can't override it}}

  @objcDirect convenience init(name: String) { self.init(size: name.count) }

  // Another direct initializer the header declares is fine.
  @objcDirect convenience init(nick: String) { self.init(name: nick) }

  @objcDirect convenience init(alias: String) { self.init(size: alias.count) }
  // expected-error@-1 {{an '@objcDirect' initializer cannot override a superclass declaration}}

  @objcDirect convenience init(rawName: String) { self.init(raw: rawName.count) }
  // expected-error@-1 {{an '@objcDirect' initializer must delegate to an initializer every subclass can override}}

  // Every 'self.init' counts.
  @objcDirect convenience init(either: Int) {
    if either > 0 { self.init(size: either) } else { self.init(raw: either) }
    // expected-error@-1 {{an '@objcDirect' initializer must delegate to an initializer every subclass can override}}
  }

  @objcDirect init(count: Int) { super.init() }
  // expected-error@-1 {{a designated initializer in an '@objc @implementation' extension can't be '@objcDirect'}}
  // expected-note@-2 {{a subclass could neither override nor hide it}}
  // expected-note@-3 {{add 'convenience' keyword to make this a convenience initializer}} {{15-15=convenience }}

  @objcDirect convenience init(seed: Int) { self.init(size: seed) }
  // expected-error@-1 {{'init(seed:)' can't be '@objcDirect': the header makes it a designated initializer}}
  // expected-note@-2 {{a subclass could neither override nor hide it}}

  // 'init(seed:)' gets the error above, not one per delegation too.
  @objcDirect convenience init(otherSeed: Int) { self.init(seed: otherSeed) }
}

// 'init()' is inherited from NSObject, whose header declares it.
@objc @implementation extension Gadget {
  @objcDirect convenience init(tag: Int) { self.init() }
  // expected-error@-1 {{'init(tag:)' can't be '@objcDirect': the header makes it a designated initializer}}
  // expected-note@-2 {{a subclass could neither override nor hide it}}
}

@objc(Named) @implementation extension Gadget {
  @objcDirect convenience init(label: String) { self.init() }
  // expected-error@-1 {{'init(label:)' can't be '@objcDirect': the header makes it a designated initializer}}
  // expected-note@-2 {{a subclass could neither override nor hide it}}
}

// The header has to change first, so there's no 'convenience' fix-it.
@objc @implementation extension Sprocket {
  @objcDirect init(size: Int) { super.init() }
  // expected-error@-1 {{a designated initializer in an '@objc @implementation' extension can't be '@objcDirect'}}
  // expected-note@-2 {{a subclass could neither override nor hide it}}
}

@objc @implementation extension Doohickey {
  @objcDirect convenience init(size: Int) { self.init() }
  // expected-error@-1 {{'init(size:)' can't be '@objcDirect': the header makes it a designated initializer}}
  // expected-note@-2 {{a subclass could neither override nor hide it}}
}

extension Base {
  @objcDirect convenience init(twice: Int) { self.init(seed: twice * 2) }
  // expected-error@-1 {{an '@objcDirect' initializer must delegate to an initializer every subclass can override}}
}

// 'init(seed:)' here is the importer's copy of Base's.
extension TaggedMid {
  @objcDirect convenience init(thrice: Int) { self.init(seed: thrice * 3) }
  // expected-error@-1 {{an '@objcDirect' initializer must delegate to an initializer every subclass can override}}
}

// Another module's header gets the same advice.
extension Seeded {
  @objcDirect convenience init(twice: Int) { self.init(seed: twice * 2) }
  // expected-error@-1 {{an '@objcDirect' initializer must delegate to an initializer every subclass can override}}
}

//--- subclass.swift

import Foundation

class Sub: Base {
  // expected-feature-warning@-1 {{Objective-C code can initialize 'Sub' with direct designated initializer 'init(seed:)' of 'Base', which skips the initializers of 'Sub'}}
  var helper = NSObject()
}
class TaggedLeaf: TaggedMid {}
// expected-feature-warning@-1 {{Objective-C code can initialize 'TaggedLeaf' with direct designated initializer 'init(seed:)' of 'Base', which skips the initializers of 'TaggedLeaf'}}

extension Base {
  convenience init(double seed: Int) { self.init(seed: seed * 2) }
}

func use() {
  _ = Sub(seed: 1)
  _ = Sub(count: 1)
  _ = Sub(double: 1)
  _ = TaggedLeaf(seed: 1)
}

@objc @implementation extension ImplSub {}
// expected-feature-warning@-1 {{Objective-C code can initialize 'ImplSub' with direct designated initializer 'init(seed:)' of 'Base', which skips the initializers of 'ImplSub'}}

//--- ImplBase.h

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
@interface ImplBase : NSObject
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct))
    NS_DESIGNATED_INITIALIZER;
// expected-note@-2 3 {{remove 'NS_DESIGNATED_INITIALIZER' from 'init(seed:)'; 'ImplBase' needs a designated initializer that isn't direct}}
- (instancetype)init NS_UNAVAILABLE;
@end

@interface ImplBaseSub : ImplBase
@end
NS_ASSUME_NONNULL_END

//--- implbase.swift

import Foundation

@objc @implementation extension ImplBase {
  @objcDirect init(seed: Int) { super.init() }
  // expected-error@-1 {{a designated initializer in an '@objc @implementation' extension can't be '@objcDirect'}}
  // expected-note@-2 {{a subclass could neither override nor hide it}}
}

// The warning reads the header's declaration, not the implementation.
class ImplBaseChild: ImplBase {}
// expected-warning@-1 {{Objective-C code can initialize 'ImplBaseChild' with direct designated initializer 'init(seed:)' of 'ImplBase', which skips the initializers of 'ImplBaseChild'}}

@objc @implementation extension ImplBaseSub {}
// expected-warning@-1 {{Objective-C code can initialize 'ImplBaseSub' with direct designated initializer 'init(seed:)' of 'ImplBase', which skips the initializers of 'ImplBaseSub'}}
