//===--- TypeCheckObjC.h - Type Checking for ObjC interop -------*- C++ -*-===//
//
// This source file is part of the Swift.org open source project
//
// Copyright (c) 2014 - 2017 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
// See https://swift.org/CONTRIBUTORS.txt for the list of Swift project authors
//
//===----------------------------------------------------------------------===//
//
// This file provides utilities for type-checking interoperability with
// Objective-C.
//
//===----------------------------------------------------------------------===//
#ifndef SWIFT_SEMA_TYPE_CHECK_OBJC_H
#define SWIFT_SEMA_TYPE_CHECK_OBJC_H

#include "swift/AST/DiagnosticEngine.h"
#include "swift/AST/ForeignAsyncConvention.h"
#include "swift/AST/ForeignErrorConvention.h"
#include "llvm/ADT/PointerUnion.h"
#include <optional>

namespace swift {

class AbstractFunctionDecl;
class ASTContext;
class ConstructorDecl;
class ObjCAttr;
class SubscriptDecl;
class ValueDecl;
class VarDecl;
class InFlightDiagnostic;

/// Describes the reason why are we trying to apply @objc to a declaration.
///
/// Should only affect diagnostics. If you change this enum, also change
/// the OBJC_ATTR_SELECT macro in DiagnosticsSema.def.
class ObjCReason {
public:
  // The kind of reason.
  enum Kind {
    /// Has the '@c' attribute.
    ExplicitlyCDecl,
    /// Has the '@cxx' attribute.
    ExplicitlyCxxDecl,
    /// Has the '@_cdecl' attribute.
    ExplicitlyUnderscoreCDecl,
    /// Has the 'dynamic' modifier.
    ExplicitlyDynamic,
    /// Has an explicit '@objc' attribute.
    ExplicitlyObjC,
    /// Has an explicit '@objcmembers' attribute.
    ExplicitlyObjCMembers,
    /// Has an explicit '@IBOutlet' attribute.
    ExplicitlyIBOutlet,
    /// Has an explicit '@IBAction' attribute.
    ExplicitlyIBAction,
    /// Has an explicit '@IBSegueAction' attribute.
    ExplicitlyIBSegueAction,
    /// Has an explicit '@NSManaged' attribute.
    ExplicitlyNSManaged,
    /// Is a member of an @objc protocol.
    MemberOfObjCProtocol,
    /// Implicitly-introduced @objc.
    ImplicitlyObjC,
    /// Is an override of an @objc member.
    OverridesObjC,
    /// Is a witness to an @objc protocol requirement.
    WitnessToObjC,
    /// Has an explicit '@IBInspectable' attribute.
    ExplicitlyIBInspectable,
    /// Has an explicit '@GKInspectable' attribute.
    ExplicitlyGKInspectable,
    /// Is it a member of an @objc extension of a class.
    MemberOfObjCExtension,
    /// Is it a member of an \@objc \@implementation extension.
    MemberOfObjCImplementationExtension,
    /// Has an explicit '@objc' attribute added by an access note, rather than
    /// written in source code.
    ExplicitlyObjCByAccessNote,
    /// Has an explicit '@objcDirect' attribute.
    ExplicitlyObjCDirect,

    // These kinds do not appear in diagnostics.

    /// Is it a member of an @objcMembers class.
    MemberOfObjCMembersClass,
    /// A member of an Objective-C-defined class or subclass.
    MemberOfObjCSubclass,
    /// Is a member of an @objc enum.
    ElementOfObjCEnum,
    /// An accessor to a property.
    Accessor,
  };

private:
  Kind kind;

  /// When the kind is \c WitnessToObjC, the requirement being witnessed.
  llvm::PointerUnion<ValueDecl *, DeclAttribute *> declOrAttr =
      static_cast<DeclAttribute *>(nullptr);

  ObjCReason(Kind kind, ValueDecl *decl) : kind(kind), declOrAttr(decl) { }

  static bool requiresAttr(Kind kind) {
    switch (kind) {
    case ExplicitlyCDecl:
    case ExplicitlyCxxDecl:
    case ExplicitlyUnderscoreCDecl:
    case ExplicitlyDynamic:
    case ExplicitlyObjC:
    case ExplicitlyObjCMembers:
    case ExplicitlyIBOutlet:
    case ExplicitlyIBAction:
    case ExplicitlyIBSegueAction:
    case ExplicitlyNSManaged:
    case ExplicitlyIBInspectable:
    case ExplicitlyGKInspectable:
    case MemberOfObjCImplementationExtension:
    case ExplicitlyObjCByAccessNote:
    case ExplicitlyObjCDirect:
      return true;

    case MemberOfObjCProtocol:
    case ImplicitlyObjC:
    case OverridesObjC:
    case WitnessToObjC:
    case MemberOfObjCExtension:
    case MemberOfObjCMembersClass:
    case MemberOfObjCSubclass:
    case ElementOfObjCEnum:
    case Accessor:
      return false;
    }
  }

public:
  /// Implicit conversion from the trivial reason kinds.
  ObjCReason(Kind kind) : kind(kind) {
    assert(kind != WitnessToObjC && "Use ObjCReason::witnessToObjC()");
    assert(!requiresAttr(kind) && "Use ObjCReason(Kind, DeclAttribute*)");
  }

  ObjCReason(Kind kind, const DeclAttribute *attr)
      : kind(kind), declOrAttr(const_cast<DeclAttribute *>(attr)) {
    // const_cast above because it's difficult to get a non-const DeclAttribute.
    assert(requiresAttr(kind) && "Use ObjCReason(Kind)");
  }

  /// Retrieve the kind of requirement.
  operator Kind() const { return kind; }

  /// Form a reason specifying that we have a witness to the given @objc
  /// requirement.
  static ObjCReason witnessToObjC(ValueDecl *requirement) {
    return ObjCReason(WitnessToObjC, requirement);
  }

  /// When the entity should be @objc because it is a witness to an @objc
  /// requirement, retrieve the requirement.
  ValueDecl *getObjCRequirement() const {
    assert(kind == WitnessToObjC);
    return cast<ValueDecl *>(declOrAttr);
  }

  DeclAttribute *getAttr() const {
    if (!requiresAttr(kind))
      return nullptr;
    return cast<DeclAttribute *>(declOrAttr);
  }

  // The foreign language targeted by the context.
  ForeignLanguage getForeignLanguage() const {
    if (kind == ExplicitlyCDecl)
      return ForeignLanguage::C;
    if (kind == ExplicitlyCxxDecl)
      return ForeignLanguage::Cxx;
    return ForeignLanguage::ObjectiveC;
  }

  void setAttrInvalid() const;

  /// Emit an additional diagnostic describing why we are applying @objc to the
  /// decl, if this is not obvious from the decl itself.
  void describe(const Decl *VD) const;
};

/// Determine how to diagnose conflicts due to inferring @objc with this
/// particular reason.
DiagnosticBehavior
behaviorLimitForObjCReason(ObjCReason reason, ASTContext &ctx);

/// Returns the ObjCReason for this ObjCAttr to be attached to the declaration.
ObjCReason objCReasonForObjCAttr(const ObjCAttr *attr);

/// Return the %select discriminator for the OBJC_ATTR_SELECT macro used to
/// complain about the correct attribute during @objc inference.
unsigned getObjCDiagnosticAttrKind(ObjCReason reason);

/// Determine whether the given function can be represented in Objective-C,
/// and figure out its foreign error convention (if any).
bool isRepresentableInLanguage(
    const AbstractFunctionDecl *AFD, ObjCReason Reason,
    std::optional<ForeignAsyncConvention> &asyncConvention,
    std::optional<ForeignErrorConvention> &errorConvention);

/// Determine whether the given variable can be represented in Objective-C.
bool isRepresentableInObjC(const VarDecl *VD, ObjCReason Reason);

/// Determine whether the given subscript can be represented in Objective-C.
bool isRepresentableInObjC(const SubscriptDecl *SD, ObjCReason Reason);

/// Check whether the given declaration can be represented in Objective-C.
bool canBeRepresentedInObjC(const ValueDecl *decl);

/// Adds a note on \p init, a direct initializer from a header, saying why the
/// header makes it designated and how to change that.
void diagnoseObjCDirectDesignatedInitInHeader(const ConstructorDecl *init);

/// Returns true if an 'objc_direct_members' block, not its own 'objc_direct',
/// makes \p decl direct, otherwise false. \p decl is imported from a header.
bool isObjCDirectByMembersBlock(const ValueDecl *decl);

/// Diagnoses \p classDecl, a Swift class or a class that an
/// '@objc @implementation' implements, at \p where, if an Objective-C
/// ancestor declares a direct designated initializer. Objective-C code can run
/// that initializer on an instance of \p classDecl, e.g. through a factory
/// method, which skips the initializers of \p classDecl. A class that declares
/// no stored property and no designated initializer gets no diagnostic.
void diagnoseObjCDirectDesignatedInitAncestor(const ClassDecl *classDecl,
                                              const Decl *where);

/// A rule that rules out '@objcDirect' on a declaration.
enum class ObjCDirectRejection {
  InitializerOrDeinitializer,
  Accessor,
  ProtocolMember,
  NotAtFileScope,
  ClassNotObjC,
  AccessLevel,
  Dynamic,
  IBAction,
  IBOutlet,
  Override,
};

/// Returns the first rule that rules out '@objcDirect' on \p VD, if a rule
/// does, otherwise none. The rules are the cheap tests of the attribute
/// checker, which also runs semantic tests, e.g. for an overridden member.
std::optional<ObjCDirectRejection> getObjCDirectRejection(const ValueDecl *VD);

/// Returns true if '@objcDirect' can go on \p VD: a method, property or
/// subscript of a non-generic class exposed to Objective-C, visible to the
/// whole module, without an attribute that rules it out, e.g. 'dynamic' or
/// 'override', otherwise false.
/// The attribute checker diagnoses the rest, but it can run after the
/// inference of '@objc' or 'final'.
bool isObjCDirectApplicable(const ValueDecl *VD);

/// Returns true if a use of \p decl, a direct declaration, that needs the
/// runtime is an error, otherwise false, for a warning in the ObjCDirect group.
/// The use is always an error for a member written '@objcDirect' or
/// implemented by an '@objc @implementation' in this module, and in the next
/// language mode for a member that a header declares.
bool isObjCDirectMisuseError(const ValueDecl *decl);

/// Returns true if key-value coding reaches the instance variable of \p var, a
/// direct property, although it finds no accessor, otherwise false. It does if
/// Objective-C implements the property, but not if \p module implements it in
/// an '@objc @implementation', which gives the instance variable no type
/// encoding.
bool canKeyValueCodingReachStorage(const VarDecl *var,
                                   const ModuleDecl *module);

/// Attach Fix-Its to the given diagnostic that updates the name of the
/// given declaration to the desired target name.
///
/// \returns false if the name could not be fixed.
bool fixDeclarationName(InFlightDiagnostic &diag, const ValueDecl *decl,
                        DeclName targetName);

/// Fix the Objective-C name of the given declaration to match the provided
/// Objective-C selector.
///
/// \param ignoreImpliedName When true, ignore the implied name of the
/// given declaration, because it no longer applies.
///
/// For properties, the selector should be a zero-parameter selector of the
/// given property's name.
bool fixDeclarationObjCName(InFlightDiagnostic &diag, const Decl *decl,
                            ObjCSelector name, ObjCSelector targetName,
                            bool ignoreImpliedName = false);

} // end namespace swift

#endif // SWIFT_SEMA_TYPE_CHECK_OBJC_H
