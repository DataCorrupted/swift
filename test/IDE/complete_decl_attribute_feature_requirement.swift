// This contains code completion test cases for features covered by experimental
// feature flags, and tests both the case when the feature is disabled and when
// it's enabled. When a feature becomes non-experimental, move its test cases
// into the normal complete_decl_attribute.swift test file.

// RUN: %batch-code-completion -filecheck-additional-suffix _DISABLED
// RUN: %batch-code-completion -filecheck-additional-suffix _ENABLED \
// RUN:   -enable-experimental-feature ObjCDirect

// REQUIRES: objc_interop
// REQUIRES: swift_feature_ObjCDirect

// NOTE: Please do not include the ", N items" after "Begin completions". The
// item count creates needless merge conflicts given that an "End completions"
// line exists for each test.

class ObjCDirectFeature {
  @#^ON_METHOD^# func direct() {}
}
// ON_METHOD_DISABLED-NOT: objcDirect
// ON_METHOD-DAG: Keyword/None: objc[#Func Attribute#]; name=objc{{$}}
// ON_METHOD_ENABLED-DAG: Keyword/None: objcDirect[#Func Attribute#]; name=objcDirect{{$}}
// ON_METHOD_DISABLED-NOT: objcDirect
