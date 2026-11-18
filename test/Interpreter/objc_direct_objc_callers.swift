// Objective-C code calls @objcDirect members of Swift classes and checks the
// results at run time.

// RUN: %empty-directory(%t)
// RUN: split-file %s %t --leading-lines

// The Swift side is an object file linked into the Objective-C program.
// RUN: %target-build-swift -enable-experimental-feature ObjCDirect \
// RUN:   -parse-as-library -module-name Mod -whole-module-optimization \
// RUN:   -emit-objc-header-path %t/Mod-Swift.h -c %t/Mod.swift -o %t/Mod.o
// RUN: %target-clang -fobjc-arc -fobjc-direct-precondition-thunk -I %t \
// RUN:   -c %t/main.m -o %t/main.o
// RUN: %target-build-swift %t/Mod.o %t/main.o -o %t/a.out
// RUN: %target-codesign %t/a.out
// RUN: %target-run %t/a.out | %FileCheck %t/main.m

// The same with the Swift side optimized.
// RUN: %target-build-swift -O -enable-experimental-feature ObjCDirect \
// RUN:   -parse-as-library -module-name Mod -whole-module-optimization \
// RUN:   -c %t/Mod.swift -o %t/Mod-O.o
// RUN: %target-build-swift %t/Mod-O.o %t/main.o -o %t/a-O.out
// RUN: %target-codesign %t/a-O.out
// RUN: %target-run %t/a-O.out | %FileCheck %t/main.m

// REQUIRES: executable_test
// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

//--- Mod.swift
import Foundation

public final class Widget: NSObject {
  let seed: Int
  var items: [Int: NSString] = [:]

  @objcDirect public init(seed: Int) {
    self.seed = seed
    super.init()
  }

  @objcDirect public func doubled() -> Int { seed * 2 }

  @objc public func plain() -> Int { seed }

  @objcDirect public var level: Int = 0 {
    willSet { print("willSet \(level) -> \(newValue)") }
    didSet { print("didSet \(oldValue) -> \(level)") }
  }

  @objcDirect public static func make(seed: Int) -> Widget {
    Widget(seed: seed)
  }

  @objcDirect public static var shared: Int = 10

  @objcDirect public subscript(index: Int) -> NSString? {
    get { items[index] }
    set { items[index] = newValue }
  }

  @objcDirect public var full: Bool {
    @objc(isFull) get { items.count >= 2 }
  }

  @objcDirect public func check(_ ok: Bool) throws {
    if !ok { throw NSError(domain: "Mod", code: 1) }
  }

  @objcDirect public func describe(_ ok: Bool) throws -> NSString {
    if !ok { throw NSError(domain: "Mod", code: 2) }
    return "widget"
  }

  // NSDecimal is returned indirectly (sret).
  @objcDirect public func decimal() -> Decimal { Decimal(seed) / 2 }

  @objcDirect public func fill(_ out: UnsafeMutablePointer<Int>) -> Int {
    out.pointee = seed
    return 1
  }

  @objcDirect public func run(_ body: () -> Void) { body() }

  @objcDirect public func echo(_ x: Int) -> Int { x }

  // The weights make a shifted or badly extended argument change the sum.
  @objcDirect public func sum(_ a: Int, b: Int, c: Int, d: Int, e: Int,
                              f: Int, g: Int, h: Int, i: Int, j: Int8,
                              k: UInt16) -> Int {
    var s = a + 2 * b + 3 * c
    s += 4 * d + 5 * e + 6 * f
    s += 7 * g + 8 * h + 9 * i
    return s + 10 * Int(j) + 11 * Int(k)
  }
}

// main.m gives this class a +initialize in a category.
public final class Late: NSObject {
  @objcDirect public static func first() -> Int {
    print("+[Late first]")
    return 7
  }
}

// The number of Token objects alive.
var liveTokens = 0

public final class Token: NSObject {
  public override init() {
    liveTokens += 1
    super.init()
  }
  deinit { liveTokens -= 1 }

  @objcDirect public static var live: Int { liveTokens }
}

public final class TokenFactory: NSObject {
  @objcDirect public func copyToken() -> Token { Token() }
  @objcDirect public func mutableCopyToken() -> Token { Token() }
  @objcDirect public static func newToken() -> Token { Token() }
  @objcDirect public func makeToken() -> Token { Token() }
}

public class Base: NSObject {
  @objc public var base: Int

  public init(value: Int) {
    base = value
    super.init()
  }

  @objcDirect public convenience init(twice: Int) {
    self.init(value: twice * 2)
  }
}

public class Sub: Base {
  @objc public var extra: String

  public override init(value: Int) {
    extra = "set by Sub"
    super.init(value: value)
  }
}

// MARK: - Key-value observing and subclass instances

// main.m observes 'level'.
public final class Meter: NSObject {
  @objcDirect public var level: Int = 0
}

// Counts the change notifications it gets.
public final class MeterObserver: NSObject {
  @objc public var notifications = 0

  public override func observeValue(
    forKeyPath keyPath: String?, of object: Any?,
    change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?
  ) {
    notifications += 1
  }
}

// main.m calls a direct method of this class on a FineGauge.
public class Gauge: NSObject {
  public var scale = 1
  @objcDirect public func reading() -> Int { scale * 10 }
}

public class FineGauge: Gauge {
  public override init() {
    super.init()
    scale = 2
  }
}

//--- main.m
#import <Foundation/Foundation.h>
#import <stdio.h>
#import "Mod-Swift.h"

// A global, so the compiler can't prove that calls on it have a nil receiver.
Widget *nilWidget = nil;

static int evaluations = 0;
static NSInteger next(void) { return ++evaluations; }

// Returns YES if every byte of w's decimal result is zero.
__attribute__((noinline)) static BOOL decimalIsZero(Widget *w) {
  NSDecimal d = [w decimal];
  const unsigned char *bytes = (const unsigned char *)&d;
  for (size_t i = 0; i < sizeof d; i++)
    if (bytes[i])
      return NO;
  return YES;
}

// Prints when the runtime initializes Late.
@implementation Late (Initialize)
+ (void)initialize {
  printf("+[Late initialize]\n");
}
@end

int main(void) {
  @autoreleasepool {
    // A direct class method as the first use of a class runs +initialize first.
    printf("first=%ld\n", (long)[Late first]);
    // CHECK: +[Late initialize]
    // CHECK-NEXT: +[Late first]
    // CHECK-NEXT: first=7

    // A direct designated initializer of a final class, and a direct method.
    Widget *w = [[Widget alloc] initWithSeed:21];
    printf("doubled=%ld\n", (long)[w doubled]);
    // CHECK-NEXT: doubled=42

    // willSet and didSet run when Objective-C calls a direct setter.
    w.level = 5;
    printf("level=%ld\n", (long)w.level);
    // CHECK-NEXT: willSet 0 -> 5
    // CHECK-NEXT: didSet 0 -> 5
    // CHECK-NEXT: level=5

    // A direct class method and a direct class property.
    printf("made=%ld shared=%ld\n", (long)[[Widget makeWithSeed:4] doubled],
           (long)Widget.shared);
    Widget.shared = 42;
    printf("shared=%ld\n", (long)Widget.shared);
    // CHECK-NEXT: made=8 shared=10
    // CHECK-NEXT: shared=42

    // A direct subscript, and a direct getter renamed to isFull.
    printf("full=%d\n", w.full);
    w[0] = @"zero";
    w[1] = @"one";
    printf("w[0]=%s w[1]=%s full=%d\n", w[0].UTF8String, w[1].UTF8String,
           [w isFull]);
    // CHECK-NEXT: full=0
    // CHECK-NEXT: w[0]=zero w[1]=one full=1

    // A throwing method returns NO, or nil for an object result, and sets
    // the error.
    NSError *error = nil;
    BOOL ok = [w check:YES error:&error];
    printf("check(YES)=%d error=%s\n", ok, error ? "set" : "nil");
    ok = [w check:NO error:&error];
    printf("check(NO)=%d error=%s/%ld\n", ok, error.domain.UTF8String,
           (long)error.code);
    error = nil;
    NSString *s = [w describe:YES error:&error];
    printf("describe(YES)=%s error=%s\n", s.UTF8String, error ? "set" : "nil");
    s = [w describe:NO error:&error];
    printf("describe(NO)=%s error=%s/%ld\n", s ? s.UTF8String : "nil",
           error.domain.UTF8String, (long)error.code);
    // CHECK-NEXT: check(YES)=1 error=nil
    // CHECK-NEXT: check(NO)=0 error=Mod/1
    // CHECK-NEXT: describe(YES)=widget error=nil
    // CHECK-NEXT: describe(NO)=nil error=Mod/2

    // A nil receiver returns zero, also for an sret struct. decimalIsZero(w)
    // leaves nonzero bytes in the slot where decimalIsZero(n) gets its result.
    Widget *n = nilWidget;
    NSDecimal d = [w decimal];
    BOOL receiverZero = decimalIsZero(w);
    BOOL nilZero = decimalIsZero(n);
    printf("decimal=%s all zero: receiver=%d nil=%d\n",
           NSDecimalString(&d, nil).UTF8String, receiverZero, nilZero);
    printf("nil: doubled=%ld level=%ld\n", (long)[n doubled], (long)n.level);
    // CHECK-NEXT: decimal=10.5 all zero: receiver=0 nil=1
    // CHECK-NEXT: nil: doubled=0 level=0

    // A nil receiver writes no out-parameter, calls no block, evaluates each
    // argument once, and runs no observers.
    NSInteger out = -5;
    NSInteger filled = [n fill:&out];
    NSError *sentinel = [NSError errorWithDomain:@"sentinel" code:0 userInfo:nil];
    error = sentinel;
    s = [n describe:YES error:&error];
    __block BOOL called = NO;
    [n run:^{ called = YES; }];
    evaluations = 0;
    NSInteger echoed = [n echo:next()];
    n.level = 3;
    printf("nil: fill=%ld out=%ld describe=%s error kept=%d\n", (long)filled,
           (long)out, s ? "set" : "nil", error == sentinel);
    printf("nil: block called=%d echo=%ld evaluations=%d\n", called,
           (long)echoed, evaluations);
    // CHECK-NEXT: nil: fill=0 out=-5 describe=nil error kept=1
    // CHECK-NEXT: nil: block called=0 echo=0 evaluations=1

    // The copy, mutableCopy and new families return +1 and a plain method
    // returns +0, so no Token leaks or is released early.
    TokenFactory *f = [[TokenFactory alloc] init];
    NS_VALID_UNTIL_END_OF_SCOPE Token *held = [f copyToken];
    printf("live=%ld\n", (long)Token.live);
    held = nil;
    for (int i = 0; i < 1000; i++) {
      @autoreleasepool {
        Token *a = [f copyToken];
        Token *b = [f mutableCopyToken];
        Token *c = [TokenFactory newToken];
        Token *m = [f makeToken];
        (void)a; (void)b; (void)c; (void)m;
      }
    }
    printf("live after loop=%ld\n", (long)Token.live);
    // CHECK-NEXT: live=1
    // CHECK-NEXT: live after loop=0

    // A direct convenience initializer called on a subclass delegates to the
    // subclass's override, which initializes the subclass's property.
    Sub *sub = [[Sub alloc] initWithTwice:3];
    printf("sub: base=%ld extra=%s isSub=%d\n", (long)sub.base,
           sub.extra.UTF8String, [sub isMemberOfClass:[Sub class]]);
    // CHECK-NEXT: sub: base=6 extra=set by Sub isSub=1

    // Key-value coding finds no direct property, and doesn't write its storage.
    @try {
      (void)[w valueForKey:@"level"];
      printf("valueForKey: returned\n");
    } @catch (NSException *e) {
      printf("valueForKey: %s\n", e.name.UTF8String);
    }
    @try {
      [w setValue:@7 forKey:@"level"];
      printf("setValue:forKey: returned\n");
    } @catch (NSException *e) {
      printf("setValue:forKey: %s level=%ld\n", e.name.UTF8String,
             (long)w.level);
    }
    // CHECK-NEXT: valueForKey: NSUnknownKeyException
    // CHECK-NEXT: setValue:forKey: NSUnknownKeyException level=5

    // The runtime can't find a direct method, but finds a plain @objc one.
    printf("responds: doubled=%d plain=%d\n",
           [w respondsToSelector:NSSelectorFromString(@"doubled")],
           [w respondsToSelector:@selector(plain)]);
    // CHECK-NEXT: responds: doubled=0 plain=1

    // Eleven arguments, the last four on the stack on arm64.
    printf("sum=%ld\n",
           (long)[w sum:1 b:2 c:3 d:4 e:5 f:6 g:7 h:8 i:9 j:-3 k:65535]);
    // CHECK-NEXT: sum=721140

    // A direct setter sends no key-value observing notification, and an
    // observation that needs the property's value raises.
    Meter *meter = [Meter new];
    MeterObserver *observer = [MeterObserver new];
    [meter addObserver:observer forKeyPath:@"level"
               options:NSKeyValueObservingOptionNew context:NULL];
    meter.level = 1;
    [meter removeObserver:observer forKeyPath:@"level"];
    printf("observed: notifications=%ld\n", (long)observer.notifications);
    @try {
      [meter addObserver:observer forKeyPath:@"level"
                 options:NSKeyValueObservingOptionInitial |
                         NSKeyValueObservingOptionNew
                 context:NULL];
      printf("observe initial value: registered\n");
    } @catch (NSException *e) {
      printf("observe initial value: %s\n", e.name.UTF8String);
    }
    // CHECK-NEXT: observed: notifications=0
    // CHECK-NEXT: observe initial value: NSUnknownKeyException

    // A direct method of a class that isn't final runs on a subclass instance.
    FineGauge *fine = [FineGauge new];
    Gauge *gauge = fine;
    printf("reading: fine=%ld via Gauge=%ld\n", (long)[fine reading],
           (long)[gauge reading]);
    // CHECK-NEXT: reading: fine=20 via Gauge=20
  }
  return 0;
}
