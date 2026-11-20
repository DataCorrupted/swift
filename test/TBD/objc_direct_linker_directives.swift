// REQUIRES: objc_interop
// REQUIRES: OS=macosx
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: %target-swift-frontend -typecheck %s -enable-experimental-feature ObjCDirect \
// RUN:   -tbd-install_name toasterkit -emit-tbd -emit-tbd-path %t/hide.tbd
// RUN: %llvm-nm %t/hide.tbd | %FileCheck %s --check-prefix=HIDE
// RUN: %target-swift-frontend -typecheck %s -enable-experimental-feature ObjCDirect \
// RUN:   -tbd-install_name toasterkit -emit-tbd -emit-tbd-path %t/previous.tbd \
// RUN:   -previous-module-installname-map-file %S/Inputs/install-name-map-toasterkit.json
// RUN: %llvm-nm %t/previous.tbd | %FileCheck %s --check-prefix=PREVIOUS

import Foundation

// The direct symbol of a moved class gets linker directives too.
@available(macOS 10.13, *)
@_originallyDefinedIn(module: "ToasterKit", macOS 10.15)
@objc(Toaster) public class Toaster: NSObject {
  @objcDirect public func toast() -> Int { 1 }
}

// HIDE: D $ld$hide$os10.14$_-[Toaster toast]D
// PREVIOUS: D $ld$previous$/System/Previous/macOS/ToasterKit.dylib$$1$1.0$10.15$_-[Toaster toast]D$
