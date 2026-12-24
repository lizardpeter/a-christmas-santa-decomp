// The few platform declarations the reconstruction needs, so it compiles with a plain clang and no Apple SDK.
#pragma once
#ifdef __cplusplus
extern "C" {
#endif
typedef signed char BOOL;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#define nil ((id)0)
#define NULL 0
#define M_PI 3.14159265358979323846264338327950288
typedef struct CGPoint { float x, y; } CGPoint;
typedef struct CGSize { float width, height; } CGSize;
typedef struct CGRect { CGPoint origin; CGSize size; } CGRect;
typedef struct CGAffineTransform { float a, b, c, d, tx, ty; } CGAffineTransform;
static inline CGPoint CGPointMake(float x, float y) { CGPoint p = { x, y }; return p; }
static inline CGRect CGRectMake(float x, float y, float w, float h) { CGRect r = { { x, y }, { w, h } }; return r; }
CGAffineTransform CGAffineTransformMakeTranslation(float tx, float ty);

typedef struct __sFILE FILE;
FILE *fopen(const char *path, const char *mode);
int fclose(FILE *f);
unsigned long fread(void *p, unsigned long size, unsigned long n, FILE *f);
unsigned long fwrite(const void *p, unsigned long size, unsigned long n, FILE *f);
int sprintf(char *out, const char *format, ...);
int rand(void);
void srand(unsigned int seed);
long time(long *t);
double sin(double), cos(double), sqrt(double), fabs(double);
float acosf(float), sqrtf(float), fabsf(float);

@class NSArray, NSString, UIView, UIColor;
NSArray *NSSearchPathForDirectoriesInDomains(int directory, int domains, BOOL expandTilde);
enum { NSDocumentDirectory = 9, NSUserDomainMask = 1 };
void NSLog(NSString *format, ...);
int UIApplicationMain(int argc, char **argv, NSString *principalClass, NSString *delegateClass);
#ifdef __cplusplus
}
#endif

__attribute__((objc_root_class)) @interface NSObject { @public Class isa; }
+ (id)alloc;
+ (id)new;
- (id)init;
- (id)retain;
- (void)release;
- (id)autorelease;
- (void)dealloc;
@end
@interface NSArray : NSObject
- (unsigned int)count;
- (id)objectAtIndex:(unsigned int)index;
@end
@interface NSMutableArray : NSArray
- (void)addObject:(id)object;
@end
@interface NSSet : NSObject
- (NSArray *)allObjects;
@end
@interface NSDictionary : NSObject
+ (id)dictionaryWithObjectsAndKeys:(id)first, ...;
@end
@interface NSNumber : NSObject
+ (NSNumber *)numberWithBool:(BOOL)value;
+ (NSNumber *)numberWithInt:(int)value;
@end
@interface NSString : NSObject
+ (id)stringWithFormat:(NSString *)format, ...;
- (NSString *)stringByAppendingPathComponent:(NSString *)component;
- (const char *)UTF8String;
- (float)floatValue;
@end
@interface NSAutoreleasePool : NSObject
@end
@interface NSThread : NSObject
+ (void)sleepForTimeInterval:(double)seconds;
@end
@interface NSInvocationOperation : NSObject
- (id)initWithTarget:(id)target selector:(SEL)selector object:(id)object;
@end
@interface NSOperationQueue : NSObject
- (void)addOperation:(id)operation;
@end

@interface UIColor : NSObject
+ (UIColor *)whiteColor;
@end
@interface UIScreen : NSObject
+ (UIScreen *)mainScreen;
- (CGRect)bounds;
@end
@interface UIView : NSObject
- (id)initWithFrame:(CGRect)frame;
- (void)addSubview:(UIView *)view;
- (void)setBackgroundColor:(UIColor *)color;
- (void)setTransform:(CGAffineTransform)transform;
- (void)setMultipleTouchEnabled:(BOOL)enabled;
- (void)setUserInteractionEnabled:(BOOL)enabled;
- (BOOL)becomeFirstResponder;
@end
@interface UIWindow : UIView
- (void)makeKeyAndVisible;
@end
@interface UITextField : UIView
- (NSString *)text;
- (void)setText:(NSString *)text;
- (void)setKeyboardType:(int)type;
@end
@interface UIAlertView : UIView
- (void)setTitle:(NSString *)title;
- (void)setMessage:(NSString *)message;
- (void)setDelegate:(id)delegate;
- (int)addButtonWithTitle:(NSString *)title;
- (void)show;
@end
@interface UIEvent : NSObject
@end
@interface UITouch : NSObject
- (UIView *)view;
- (CGPoint)locationInView:(UIView *)view;
@end
enum { UIInterfaceOrientationLandscapeRight = 3 };
@interface UIApplication : NSObject
+ (UIApplication *)sharedApplication;
- (void)setStatusBarHidden:(BOOL)hidden animated:(BOOL)animated;
@end
