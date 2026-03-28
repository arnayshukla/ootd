/**
 * TFLiteForceLink.m
 *
 * Forces the linker to include TensorFlowLiteC symbols in the Runner binary.
 *
 * Problem chain without this file:
 *   1. TensorFlowLiteC ships as a static xcframework
 *   2. Dart FFI uses dlsym(RTLD_DEFAULT, "TfLiteModelCreate") at runtime
 *   3. No compiled ObjC/Swift code references those C symbols
 *   4. The linker strips them as dead code during archive builds
 *   5. dlsym returns NULL → "symbol not found"
 *
 * Solution:
 *   - Declare a dummy ObjC class so -ObjC flag forces this object file
 *     to be loaded from the static library
 *   - Reference every TFLite C API symbol that Dart FFI needs
 *   - __attribute__((used)) prevents the compiler from optimizing away
 *     the symbol references
 */

#import <Foundation/Foundation.h>
#include <stddef.h>
#include <stdint.h>

// Forward-declare ALL TFLite C API functions that Dart FFI needs.

// ── Model ──
extern void* TfLiteModelCreate(const void* model_data, size_t model_size);
extern void* TfLiteModelCreateFromFile(const char* model_path);
extern void  TfLiteModelDelete(void* model);

// ── Interpreter ──
extern void* TfLiteInterpreterCreate(void* model, void* optional_options);
extern void  TfLiteInterpreterDelete(void* interpreter);
extern int   TfLiteInterpreterAllocateTensors(void* interpreter);
extern int   TfLiteInterpreterInvoke(void* interpreter);
extern int   TfLiteInterpreterGetInputTensorCount(const void* interpreter);
extern int   TfLiteInterpreterGetOutputTensorCount(const void* interpreter);
extern void* TfLiteInterpreterGetInputTensor(const void* interpreter, int32_t input_index);
extern const void* TfLiteInterpreterGetOutputTensor(const void* interpreter, int32_t output_index);
extern int   TfLiteInterpreterResizeInputTensor(void* interpreter, int32_t input_index, const int* input_dims, int32_t input_dims_size);
extern void  TfLiteInterpreterResetVariableTensors(void* interpreter);

// ── Interpreter Options ──
extern void* TfLiteInterpreterOptionsCreate(void);
extern void  TfLiteInterpreterOptionsDelete(void* options);
extern void  TfLiteInterpreterOptionsSetNumThreads(void* options, int32_t num_threads);

// ── Tensor ──
extern int         TfLiteTensorType(const void* tensor);
extern int         TfLiteTensorNumDims(const void* tensor);
extern int         TfLiteTensorDim(const void* tensor, int32_t dim_index);
extern size_t      TfLiteTensorByteSize(const void* tensor);
extern const char* TfLiteTensorName(const void* tensor);
extern void*       TfLiteTensorData(const void* tensor);
extern int         TfLiteTensorCopyFromBuffer(void* tensor, const void* input_data, size_t input_data_size);
extern int         TfLiteTensorCopyToBuffer(const void* output_tensor, void* output_data, size_t output_data_size);

// ── Dummy ObjC class ──
// The -ObjC linker flag forces the linker to load ALL object files from
// static libraries that contain Objective-C classes. By defining this
// class here, the entire TFLiteForceLink.o object file is guaranteed to
// be included — and with it, all the TFLite symbol references below.
@interface TFLiteForceLinkAnchor : NSObject
@end

@implementation TFLiteForceLinkAnchor
@end

// Function pointer table — __attribute__((used)) tells the compiler not to
// dead-strip these references, and since this object file is force-loaded
// by -ObjC (via TFLiteForceLinkAnchor above), the linker must resolve
// every symbol listed here from TensorFlowLiteC.
__attribute__((used))
static volatile const void* _tflite_force_link_symbols[] = {
    // Model
    (const void*)&TfLiteModelCreate,
    (const void*)&TfLiteModelCreateFromFile,
    (const void*)&TfLiteModelDelete,
    // Interpreter
    (const void*)&TfLiteInterpreterCreate,
    (const void*)&TfLiteInterpreterDelete,
    (const void*)&TfLiteInterpreterAllocateTensors,
    (const void*)&TfLiteInterpreterInvoke,
    (const void*)&TfLiteInterpreterGetInputTensorCount,
    (const void*)&TfLiteInterpreterGetOutputTensorCount,
    (const void*)&TfLiteInterpreterGetInputTensor,
    (const void*)&TfLiteInterpreterGetOutputTensor,
    (const void*)&TfLiteInterpreterResizeInputTensor,
    (const void*)&TfLiteInterpreterResetVariableTensors,
    // Interpreter Options
    (const void*)&TfLiteInterpreterOptionsCreate,
    (const void*)&TfLiteInterpreterOptionsDelete,
    (const void*)&TfLiteInterpreterOptionsSetNumThreads,
    // Tensor
    (const void*)&TfLiteTensorType,
    (const void*)&TfLiteTensorNumDims,
    (const void*)&TfLiteTensorDim,
    (const void*)&TfLiteTensorByteSize,
    (const void*)&TfLiteTensorName,
    (const void*)&TfLiteTensorData,
    (const void*)&TfLiteTensorCopyFromBuffer,
    (const void*)&TfLiteTensorCopyToBuffer,
};
