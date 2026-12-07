#ifndef MATMUL_CUDA_H
#define MATMUL_CUDA_H

typedef struct CudaMatmul CudaMatmul;

CudaMatmul *cuda_prepare(int n);
void cuda_multiply(CudaMatmul *gpu, const double *a, const double *b, double *c,
                   double *kernel_seconds, double *total_seconds);
void cuda_release(CudaMatmul *gpu);

#endif
