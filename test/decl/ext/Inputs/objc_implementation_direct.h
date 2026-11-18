#import <Foundation/Foundation.h>

@interface DirectImplClass : NSObject

- (void)plainMethod;
- (void)anotherPlainMethod;
- (int)directMethod __attribute__((objc_direct));
- (int)anotherDirectMethod __attribute__((objc_direct));

@property(direct) int directProperty;
@property(direct) int anotherDirectProperty;
@property int plainProperty;
@property int anotherPlainProperty;

@end

@protocol DirectImplReadable
- (int)readValue;
@end

@interface DirectImplReader : NSObject
- (int)readValue __attribute__((objc_direct));
@end

@interface DirectImplClash : NSObject
@end

@interface DirectImplClash (Other)
- (void)other;
@end

@interface DirectImplFinal : NSObject
- (void)freeze __attribute__((objc_direct));
+ (void)tick __attribute__((objc_direct));
@end

@interface DirectImplRenamed : NSObject
@property (direct, getter=isDirty) BOOL dirty;
@property (direct, readonly, getter=isFrozen) BOOL frozen;
@property (direct, getter=isOpen) BOOL open;
@property (direct, setter=storeLimit:) NSInteger limit;
@property (direct, getter=isStale) BOOL stale;
@property (direct, getter=isValid) BOOL valid;
@end
@interface DirectImplRenamedSwift : NSObject
@property (direct, getter=isDirty) BOOL dirty;
@end

#define DIRECT_IMPL_EXPORT __attribute__((visibility("default")))
DIRECT_IMPL_EXPORT
@interface DirectImplExported : NSObject
- (int)exported __attribute__((objc_direct)) DIRECT_IMPL_EXPORT;
- (int)exportedPublic __attribute__((objc_direct)) DIRECT_IMPL_EXPORT;
- (int)classOnly __attribute__((objc_direct));
@property (direct) int count;
- (int)count __attribute__((objc_direct)) DIRECT_IMPL_EXPORT;
@property (direct, readonly) int total DIRECT_IMPL_EXPORT;
@property (class, direct, readonly) int live DIRECT_IMPL_EXPORT;
@end

@interface DirectImplLoader : NSObject
- (void)loadWithCompletionHandler:(void (^)(NSInteger))handler __attribute__((objc_direct));
@end
@interface DirectImplLoaderMarked : NSObject
- (void)loadWithCompletionHandler:(void (^)(NSInteger))handler __attribute__((objc_direct));
@end
@interface DirectImplLoaderExplicit : NSObject
- (void)loadWithCompletionHandler:(void (^)(NSInteger))handler __attribute__((objc_direct));
@end

@interface DirectImplAccessors : NSObject

// Only one accessor is direct.
@property int directGetter;
- (int)directGetter __attribute__((objc_direct));
@property int anotherDirectGetter;
- (int)anotherDirectGetter __attribute__((objc_direct));
@property int directSetter;
- (void)setDirectSetter:(int)value __attribute__((objc_direct));
- (NSInteger)objectAtIndexedSubscript:(NSInteger)index
    __attribute__((objc_direct));
- (void)setObject:(NSInteger)object atIndexedSubscript:(NSInteger)index;

// The property is direct, but the setter is plain.
@property(direct) int plainSetter;
- (void)setPlainSetter:(int)value;

// All accessors are direct, but the property is not.
@property int directAccessors;
- (int)directAccessors __attribute__((objc_direct));
- (void)setDirectAccessors:(int)value __attribute__((objc_direct));
@property int anotherDirectAccessors;
- (int)anotherDirectAccessors __attribute__((objc_direct));
- (void)setAnotherDirectAccessors:(int)value __attribute__((objc_direct));
@property(readonly) int directReadOnly;
- (int)directReadOnly __attribute__((objc_direct));
@property(readonly) int anotherDirectReadOnly;
- (int)anotherDirectReadOnly __attribute__((objc_direct));

// The property is direct, but the getter is plain.
@property(direct, readonly) int plainGetter;
- (int)plainGetter;
@property(direct, readonly) int anotherPlainGetter;
- (int)anotherPlainGetter;

@end

// No designated initializers marked, so the direct one is designated.
@interface DirectImplSeedBase : NSObject
- (instancetype)initWithSeed:(NSInteger)seed __attribute__((objc_direct));
@end
@interface DirectImplSeedSub : DirectImplSeedBase
@end
