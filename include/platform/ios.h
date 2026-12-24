// The few platform declarations the reconstruction needs, so it compiles with a plain clang and no Apple SDK.
#pragma once
#ifdef __cplusplus
extern "C" {
#endif
typedef signed char BOOL;
#define YES ((BOOL)1)
#define NO ((BOOL)0)
#define nil ((id)0)
#define M_PI 3.14159265358979323846264338327950288
typedef struct CGPoint { float x, y; } CGPoint;
typedef struct CGSize { float width, height; } CGSize;
static inline CGPoint CGPointMake(float x, float y) { CGPoint p = { x, y }; return p; }

typedef struct __sFILE FILE;
FILE *fopen(const char *path, const char *mode);
int fclose(FILE *f);
unsigned long fwrite(const void *p, unsigned long size, unsigned long n, FILE *f);
int sprintf(char *out, const char *format, ...);
double sin(double), cos(double), sqrt(double), fabs(double);
float acosf(float), sqrtf(float), fabsf(float);

@class NSArray, NSString;
NSArray *NSSearchPathForDirectoriesInDomains(int directory, int domains, BOOL expandTilde);
enum { NSDocumentDirectory = 9, NSUserDomainMask = 1 };
#ifdef __cplusplus
}
#endif

__attribute__((objc_root_class)) @interface NSObject { @public Class isa; }
+ (id)alloc;
- (id)init;
@end
@interface NSArray : NSObject
- (id)objectAtIndex:(unsigned int)index;
@end
@interface NSString : NSObject
- (NSString *)stringByAppendingPathComponent:(NSString *)component;
- (const char *)UTF8String;
@end
@interface UITextField : NSObject
@end
