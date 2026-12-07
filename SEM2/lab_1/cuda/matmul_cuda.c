#include <cuda.h>
#include <stdio.h>
#include <stdlib.h>

#include "../../wall_time.h"
#include "matmul_cuda.h"
#include "matmul_ptx.h"

struct CudaMatmul {
    CUdevice device;
    CUmodule module;
    CUfunction kernel;
    CUevent start, stop;
    CUdeviceptr a, b, c;
    int n;
    size_t bytes;
};

static void cuda_check(CUresult status, const char *operation)
{
    if (status != CUDA_SUCCESS) {
        const char *message = NULL;
        cuGetErrorString(status, &message);
        fprintf(stderr, "%s: %s (CUDA error %d)\n", operation,
                message ? message : "Unknown error", (int)status);
        exit(EXIT_FAILURE);
    }
}

#define CUDA_CHECK(call) cuda_check((call), #call)

CudaMatmul *cuda_prepare(int n)
{
    CudaMatmul *gpu = malloc(sizeof *gpu);
    if (!gpu) {
        fputs("Cannot allocate CUDA state\n", stderr);
        exit(EXIT_FAILURE);
    }

    CUcontext context;
    CUDA_CHECK(cuInit(0));
    CUDA_CHECK(cuDeviceGet(&gpu->device, 0));
    CUDA_CHECK(cuDevicePrimaryCtxRetain(&context, gpu->device));
    CUDA_CHECK(cuCtxSetCurrent(context));
    CUDA_CHECK(cuModuleLoadData(&gpu->module, matmul_ptx));
    CUDA_CHECK(cuModuleGetFunction(&gpu->kernel, gpu->module, "matmul"));
    gpu->n = n;
    gpu->bytes = (size_t)n * n * sizeof(double);
    CUDA_CHECK(cuMemAlloc(&gpu->a, gpu->bytes));
    CUDA_CHECK(cuMemAlloc(&gpu->b, gpu->bytes));
    CUDA_CHECK(cuMemAlloc(&gpu->c, gpu->bytes));
    CUDA_CHECK(cuEventCreate(&gpu->start, CU_EVENT_DEFAULT));
    CUDA_CHECK(cuEventCreate(&gpu->stop, CU_EVENT_DEFAULT));
    return gpu;
}

void cuda_multiply(CudaMatmul *gpu, const double *a, const double *b, double *c,
                   double *kernel_seconds, double *total_seconds)
{
    unsigned int grid = (gpu->n + CUDA_TILE_SIZE - 1) / CUDA_TILE_SIZE;
    void *args[] = {&gpu->a, &gpu->b, &gpu->c, &gpu->n};

    double start = wall_time();
    CUDA_CHECK(cuMemcpyHtoD(gpu->a, a, gpu->bytes));
    CUDA_CHECK(cuMemcpyHtoD(gpu->b, b, gpu->bytes));
    CUDA_CHECK(cuEventRecord(gpu->start, NULL));
    CUDA_CHECK(cuLaunchKernel(gpu->kernel, grid, grid, 1, CUDA_TILE_SIZE,
                              CUDA_TILE_SIZE, 1, 0, NULL, args, NULL));
    CUDA_CHECK(cuEventRecord(gpu->stop, NULL));
    CUDA_CHECK(cuMemcpyDtoH(c, gpu->c, gpu->bytes));
    *total_seconds = wall_time() - start;

    float milliseconds;
    CUDA_CHECK(cuEventElapsedTime(&milliseconds, gpu->start, gpu->stop));
    *kernel_seconds = milliseconds / 1000.0;
}

void cuda_release(CudaMatmul *gpu)
{
    CUDA_CHECK(cuEventDestroy(gpu->stop));
    CUDA_CHECK(cuEventDestroy(gpu->start));
    CUDA_CHECK(cuMemFree(gpu->c));
    CUDA_CHECK(cuMemFree(gpu->b));
    CUDA_CHECK(cuMemFree(gpu->a));
    CUDA_CHECK(cuModuleUnload(gpu->module));
    CUDA_CHECK(cuCtxSetCurrent(NULL));
    CUDA_CHECK(cuDevicePrimaryCtxRelease(gpu->device));
    free(gpu);
}
