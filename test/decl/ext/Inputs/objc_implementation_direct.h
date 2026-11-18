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
