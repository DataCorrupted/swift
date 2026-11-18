// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: split-file %s %t
// RUN: %target-swift-frontend -typecheck -verify -import-objc-header %t/Bridge.h \
// RUN:   -verify-additional-file %t/Bridge.h %t/main.swift %t/plain.swift \
// RUN:   -enable-experimental-feature ObjCDirect
// RUN: %target-swift-frontend -typecheck -verify -verify-ignore-unrelated \
// RUN:   -import-objc-header %t/Bridge.h %t/plain.swift

// The module's own ObjC half gets the same checks.
// RUN: %target-swift-frontend -typecheck -verify -module-name Mixed \
// RUN:   -import-underlying-module -I %t -verify-additional-file %t/Mixed.h \
// RUN:   %t/mixed.swift -enable-experimental-feature ObjCDirect

//--- Bridge.h

#import <Foundation/Foundation.h>

@interface BWidget : NSObject
- (void)ping;
// expected-note@-1 {{'ping()' previously declared here}}
- (void)pong __attribute__((objc_direct));
// expected-note@-1 {{'pong()' previously declared here}}
@property (direct) NSInteger dlevel;
// expected-note@-1 {{getter for 'dlevel' declared here}}
// expected-note@-2 {{setter for 'dlevel' declared here}}
@property NSInteger rlevel;
- (NSInteger)rlevel __attribute__((objc_direct));
// expected-note@-1 {{getter for 'rlevel' declared here}}
- (void)pang __attribute__((objc_direct));
// expected-note@-1 {{'pang()' previously declared here}}
- (void)pung __attribute__((objc_direct));
// expected-note@-1 {{method 'pung()' declared here}}
@end

@interface BHost : NSObject <NSCacheDelegate>
@end

//--- main.swift

import Foundation

// A Swift method may implement one the bridging header declares, but a direct
// one doesn't: '[widget ping]' finds no method-list entry, and the generated
// header would redeclare 'pong'.
extension BWidget {
  @objcDirect @objc(ping) func ping() {}
  // expected-error@-1 {{method 'ping()' with Objective-C selector 'ping' conflicts with previous declaration with the same Objective-C selector}}

  @objcDirect @objc(pong) func pong() {}
  // expected-error@-1 {{method 'pong()' with Objective-C selector 'pong' conflicts with previous declaration with the same Objective-C selector}}

  @objcDirect @objc(dlevel) var swiftLevel: Int { get { 0 } set {} }
  // expected-error@-1 {{getter for 'swiftLevel' with Objective-C selector 'dlevel' conflicts with getter for 'dlevel' with the same Objective-C selector}}
  // expected-error@-2 {{setter for 'swiftLevel' with Objective-C selector 'setDlevel:' conflicts with setter for 'dlevel' with the same Objective-C selector}}

  @objcDirect @objc(rlevel) var swiftRLevel: Int { 0 }
  // expected-error@-1 {{getter for 'swiftRLevel' with Objective-C selector 'rlevel' conflicts with getter for 'rlevel' with the same Objective-C selector}}
}

// Plain '@objc' doesn't load the class's methods first (a TODO), so a method of
// a protocol the header adopts can still be implemented in Swift.
extension BHost {
  @objc func cache(_ cache: NSCache<AnyObject, AnyObject>, willEvictObject obj: Any) {}
}

//--- plain.swift

import Foundation

// A plain method doesn't implement a direct one either: it doesn't define the
// direct symbol, so ObjC callers and message sends would reach different bodies.
// That holds under another Swift name too, and without the feature.
extension BWidget {
  @objc func pang() {}
  // expected-error@-1 {{method 'pang()' with Objective-C selector 'pang' conflicts with previous declaration with the same Objective-C selector}}

  @objc(pung) func renamedPung() {}
  // expected-error@-1 {{method 'renamedPung()' with Objective-C selector 'pung' conflicts with method 'pung()' with the same Objective-C selector}}
}

//--- module.modulemap

module Mixed {
  header "Mixed.h"
}

//--- Mixed.h

#import <Foundation/Foundation.h>

@interface MWidget : NSObject
- (void)pong __attribute__((objc_direct));
// expected-note@-1 {{'pong()' previously declared here}}
- (void)pang __attribute__((objc_direct));
// expected-note@-1 {{'pang()' previously declared here}}
@end

//--- mixed.swift

import Foundation

extension MWidget {
  @objcDirect func pong() {}
  // expected-error@-1 {{method 'pong()' with Objective-C selector 'pong' conflicts with previous declaration with the same Objective-C selector}}

  @objc func pang() {}
  // expected-error@-1 {{method 'pang()' with Objective-C selector 'pang' conflicts with previous declaration with the same Objective-C selector}}
}
