// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// A property's setter selector can grow the selector table during a lookup.
// MallocScribble makes a read of a freed entry crash.

// RUN: %empty-directory(%t)
// RUN: split-file %s %t

// A direct member loads the selector when it's recorded.
// RUN: env MallocScribble=1 not %target-swift-frontend -typecheck -I %t \
// RUN:   %t/direct.swift -enable-experimental-feature ObjCDirect 2>&1 \
// RUN:   | %FileCheck %s

// One more entry first changes when the table grows.
// RUN: env MallocScribble=1 not %target-swift-frontend -typecheck -I %t \
// RUN:   %t/shifted.swift -enable-experimental-feature ObjCDirect 2>&1 \
// RUN:   | %FileCheck %s

// An explicit '@objc' name loads it too.
// RUN: env MallocScribble=1 not %target-swift-frontend -typecheck -I %t \
// RUN:   %t/plain.swift 2>&1 | %FileCheck %s

// Each method clashes with a property getter's selector.
// CHECK: error: method 'g29()' with Objective-C selector 'p29' conflicts with getter for 'p29'

//--- module.modulemap

module Wide {
  header "Wide.h"
}

//--- Wide.h

#import <Foundation/Foundation.h>

#define P(n) @property (nonatomic) NSInteger p##n;
@interface Wide : NSObject
P(0) P(1) P(2) P(3) P(4) P(5) P(6) P(7) P(8) P(9)
P(10) P(11) P(12) P(13) P(14) P(15) P(16) P(17) P(18) P(19)
P(20) P(21) P(22) P(23) P(24) P(25) P(26) P(27) P(28) P(29)
@end

//--- direct.swift

import Foundation
import Wide

extension Wide {
  @objcDirect @objc(p0) func g0() -> Int { 0 }
  @objcDirect @objc(p1) func g1() -> Int { 1 }
  @objcDirect @objc(p2) func g2() -> Int { 2 }
  @objcDirect @objc(p3) func g3() -> Int { 3 }
  @objcDirect @objc(p4) func g4() -> Int { 4 }
  @objcDirect @objc(p5) func g5() -> Int { 5 }
  @objcDirect @objc(p6) func g6() -> Int { 6 }
  @objcDirect @objc(p7) func g7() -> Int { 7 }
  @objcDirect @objc(p8) func g8() -> Int { 8 }
  @objcDirect @objc(p9) func g9() -> Int { 9 }
  @objcDirect @objc(p10) func g10() -> Int { 10 }
  @objcDirect @objc(p11) func g11() -> Int { 11 }
  @objcDirect @objc(p12) func g12() -> Int { 12 }
  @objcDirect @objc(p13) func g13() -> Int { 13 }
  @objcDirect @objc(p14) func g14() -> Int { 14 }
  @objcDirect @objc(p15) func g15() -> Int { 15 }
  @objcDirect @objc(p16) func g16() -> Int { 16 }
  @objcDirect @objc(p17) func g17() -> Int { 17 }
  @objcDirect @objc(p18) func g18() -> Int { 18 }
  @objcDirect @objc(p19) func g19() -> Int { 19 }
  @objcDirect @objc(p20) func g20() -> Int { 20 }
  @objcDirect @objc(p21) func g21() -> Int { 21 }
  @objcDirect @objc(p22) func g22() -> Int { 22 }
  @objcDirect @objc(p23) func g23() -> Int { 23 }
  @objcDirect @objc(p24) func g24() -> Int { 24 }
  @objcDirect @objc(p25) func g25() -> Int { 25 }
  @objcDirect @objc(p26) func g26() -> Int { 26 }
  @objcDirect @objc(p27) func g27() -> Int { 27 }
  @objcDirect @objc(p28) func g28() -> Int { 28 }
  @objcDirect @objc(p29) func g29() -> Int { 29 }
}

//--- shifted.swift

import Foundation
import Wide

extension Wide {
  @objc(fill) func fill() {}
  @objcDirect @objc(p0) func g0() -> Int { 0 }
  @objcDirect @objc(p1) func g1() -> Int { 1 }
  @objcDirect @objc(p2) func g2() -> Int { 2 }
  @objcDirect @objc(p3) func g3() -> Int { 3 }
  @objcDirect @objc(p4) func g4() -> Int { 4 }
  @objcDirect @objc(p5) func g5() -> Int { 5 }
  @objcDirect @objc(p6) func g6() -> Int { 6 }
  @objcDirect @objc(p7) func g7() -> Int { 7 }
  @objcDirect @objc(p8) func g8() -> Int { 8 }
  @objcDirect @objc(p9) func g9() -> Int { 9 }
  @objcDirect @objc(p10) func g10() -> Int { 10 }
  @objcDirect @objc(p11) func g11() -> Int { 11 }
  @objcDirect @objc(p12) func g12() -> Int { 12 }
  @objcDirect @objc(p13) func g13() -> Int { 13 }
  @objcDirect @objc(p14) func g14() -> Int { 14 }
  @objcDirect @objc(p15) func g15() -> Int { 15 }
  @objcDirect @objc(p16) func g16() -> Int { 16 }
  @objcDirect @objc(p17) func g17() -> Int { 17 }
  @objcDirect @objc(p18) func g18() -> Int { 18 }
  @objcDirect @objc(p19) func g19() -> Int { 19 }
  @objcDirect @objc(p20) func g20() -> Int { 20 }
  @objcDirect @objc(p21) func g21() -> Int { 21 }
  @objcDirect @objc(p22) func g22() -> Int { 22 }
  @objcDirect @objc(p23) func g23() -> Int { 23 }
  @objcDirect @objc(p24) func g24() -> Int { 24 }
  @objcDirect @objc(p25) func g25() -> Int { 25 }
  @objcDirect @objc(p26) func g26() -> Int { 26 }
  @objcDirect @objc(p27) func g27() -> Int { 27 }
  @objcDirect @objc(p28) func g28() -> Int { 28 }
  @objcDirect @objc(p29) func g29() -> Int { 29 }
}

//--- plain.swift

import Foundation
import Wide

extension Wide {
  @objc(p0) func g0() -> Int { 0 }
  @objc(p1) func g1() -> Int { 1 }
  @objc(p2) func g2() -> Int { 2 }
  @objc(p3) func g3() -> Int { 3 }
  @objc(p4) func g4() -> Int { 4 }
  @objc(p5) func g5() -> Int { 5 }
  @objc(p6) func g6() -> Int { 6 }
  @objc(p7) func g7() -> Int { 7 }
  @objc(p8) func g8() -> Int { 8 }
  @objc(p9) func g9() -> Int { 9 }
  @objc(p10) func g10() -> Int { 10 }
  @objc(p11) func g11() -> Int { 11 }
  @objc(p12) func g12() -> Int { 12 }
  @objc(p13) func g13() -> Int { 13 }
  @objc(p14) func g14() -> Int { 14 }
  @objc(p15) func g15() -> Int { 15 }
  @objc(p16) func g16() -> Int { 16 }
  @objc(p17) func g17() -> Int { 17 }
  @objc(p18) func g18() -> Int { 18 }
  @objc(p19) func g19() -> Int { 19 }
  @objc(p20) func g20() -> Int { 20 }
  @objc(p21) func g21() -> Int { 21 }
  @objc(p22) func g22() -> Int { 22 }
  @objc(p23) func g23() -> Int { 23 }
  @objc(p24) func g24() -> Int { 24 }
  @objc(p25) func g25() -> Int { 25 }
  @objc(p26) func g26() -> Int { 26 }
  @objc(p27) func g27() -> Int { 27 }
  @objc(p28) func g28() -> Int { 28 }
  @objc(p29) func g29() -> Int { 29 }
}
