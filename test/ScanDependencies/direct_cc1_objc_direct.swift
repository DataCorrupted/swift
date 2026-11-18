// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// RUN: %empty-directory(%t)
// RUN: split-file %s %t

// A direct cc1 build, e.g. with caching, builds the codegen invocation for
// '-clang-target' from driver arguments. This invocation must also select the
// precondition-thunk ABI, e.g. for a call in a header's inline function.
// RUN: %target-swift-frontend -scan-dependencies -o %t/deps.json -I %t \
// RUN:   -module-name Test -clang-target %target-triple \
// RUN:   -disable-implicit-string-processing-module-import \
// RUN:   -disable-implicit-concurrency-module-import \
// RUN:   -experimental-clang-importer-direct-cc1-scan \
// RUN:   -enable-experimental-feature ObjCDirect %t/test.swift
// RUN: %{python} %S/../../utils/swift-build-modules.py %swift_frontend_plain \
// RUN:   %t/deps.json -o %t/Test.cmd
// RUN: %target-swift-frontend -emit-ir -module-name Test \
// RUN:   -clang-target %target-triple \
// RUN:   -disable-implicit-string-processing-module-import \
// RUN:   -disable-implicit-concurrency-module-import \
// RUN:   -enable-experimental-feature ObjCDirect %t/test.swift @%t/Test.cmd \
// RUN:   | %FileCheck %s

// '-Xcc -fno-objc-direct-precondition-thunk' keeps the old ABI.
// RUN: %target-swift-frontend -emit-ir -I %t %t/test.swift \
// RUN:   -enable-experimental-feature ObjCDirect \
// RUN:   -Xcc -fno-objc-direct-precondition-thunk \
// RUN:   | %FileCheck %s --check-prefix=OLDABI

// CHECK: call void @"-[Root g]D_thunk"(ptr
// OLDABI: call void @"\01-[Root g]"(ptr

//--- module.modulemap
module Root {
  header "Root.h"
}

//--- Root.h
__attribute__((objc_root_class))
@interface Root
- (void)g __attribute__((objc_direct));
@end

static inline void callG(Root *r) { [r g]; }

//--- test.swift
import Root

public func use(_ r: Root) { callG(r) }
