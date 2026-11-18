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
