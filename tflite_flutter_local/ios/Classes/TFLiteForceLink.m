/**
 * TFLiteForceLink.m
 *
 * Forces the linker to include TensorFlowLiteC symbols in the Runner binary.
 * Without this, the linker dead-strips them during archive builds because
 * nothing in ObjC/Swift code references them — only Dart FFI calls them at
 * runtime via dlsym(RTLD_DEFAULT, ...).
 *
 * Uses a volatile global array with __attribute__((used)) to prevent both
 * compiler optimization AND linker dead-stripping.
 */

#import <Foundation/Foundation.h>
#include <stddef.h>
#include <stdint.h>

// Forward-declare the TFLite C API functions that Dart FFI needs
extern void* TfLiteModelCreate(const void* model_data, size_t model_size);
extern void* TfLiteModelCreateFromFile(const char* model_path);
extern void  TfLiteModelDelete(void* model);
extern void* TfLiteInterpreterCreate(void* model, void* optional_options);
extern void  TfLiteInterpreterDelete(void* interpreter);
extern int   TfLiteInterpreterAllocateTensors(void* interpreter);
extern int   TfLiteInterpreterInvoke(void* interpreter);
extern int   TfLiteInterpreterGetInputTensorCount(const void* interpreter);
extern int   TfLiteInterpreterGetOutputTensorCount(const void* interpreter);
extern void* TfLiteInterpreterGetInputTensor(const void* interpreter, int32_t input_index);
extern const void* TfLiteInterpreterGetOutputTensor(const void* interpreter, int32_t output_index);
extern void* TfLiteInterpreterOptionsCreate(void);
extern void  TfLiteInterpreterOptionsDelete(void* options);
extern void  TfLiteInterpreterOptionsSetNumThreads(void* options, int32_t num_threads);

// Global volatile array of function pointers — compiler CANNOT optimize these
// away because volatile prevents dead-store elimination, and __attribute__((used))
// tells the linker to keep the symbol even without references.
__attribute__((used, section("__DATA,__tflite_link")))
static volatile const void* _tflite_force_link_symbols[] = {
    (const void*)&TfLiteModelCreate,
    (const void*)&TfLiteModelCreateFromFile,
    (const void*)&TfLiteModelDelete,
    (const void*)&TfLiteInterpreterCreate,
    (const void*)&TfLiteInterpreterDelete,
    (const void*)&TfLiteInterpreterAllocateTensors,
    (const void*)&TfLiteInterpreterInvoke,
    (const void*)&TfLiteInterpreterGetInputTensorCount,
    (const void*)&TfLiteInterpreterGetOutputTensorCount,
    (const void*)&TfLiteInterpreterGetInputTensor,
    (const void*)&TfLiteInterpreterGetOutputTensor,
    (const void*)&TfLiteInterpreterOptionsCreate,
    (const void*)&TfLiteInterpreterOptionsDelete,
    (const void*)&TfLiteInterpreterOptionsSetNumThreads,
};
