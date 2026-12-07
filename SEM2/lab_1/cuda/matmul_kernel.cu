extern "C" __global__ void matmul(const double *a, const double *b, double *c, int n)
{
    __shared__ double tile_a[TILE_SIZE][TILE_SIZE];
    __shared__ double tile_b[TILE_SIZE][TILE_SIZE];

    int x = threadIdx.x, y = threadIdx.y;
    int row = blockIdx.y * TILE_SIZE + y;
    int col = blockIdx.x * TILE_SIZE + x;
    double sum = 0.0;

    // Потоки блока загружают фрагменты A и B в общую память.
    for (int k = 0; k < n; k += TILE_SIZE) {
        tile_a[y][x] = row < n && k + x < n ? a[row * n + k + x] : 0.0;
        tile_b[y][x] = col < n && k + y < n ? b[(k + y) * n + col] : 0.0;
        __syncthreads();

        for (int i = 0; i < TILE_SIZE; ++i)
            sum += tile_a[y][i] * tile_b[i][x];
        __syncthreads();
    }

    if (row < n && col < n)
        c[row * n + col] = sum;
}
