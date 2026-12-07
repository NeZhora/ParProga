#include <errno.h>
#include <math.h>
#include <omp.h>
#include <stdio.h>
#include <stdlib.h>

#include "../wall_time.h"

typedef struct {
    double left, diagonal, right, rhs;
} Row;

static int read_int(const char *text, int min, int max)
{
    char *end;
    long value = strtol(text, &end, 10);
    return end != text && !*end && value >= min && value <= max ? (int)value : 0;
}

static double g(double y)
{
    return y * (y - 1.0) * (y + 1.0);
}

static double linearize(const double *y, Row *rows, int last, double q)
{
    double residual = 0.0;
    #pragma omp parallel for schedule(static) reduction(max:residual)
    for (int i = 1; i < last; ++i) {
        double left = y[i - 1], center = y[i], right = y[i + 1];
        double f = (center - left) + (center - right) +
                   q * (g(left) + 10.0 * g(center) + g(right));
        rows[i] = (Row){
            i > 1 ? -1.0 + q * (3.0 * left * left - 1.0) : 0.0,
            2.0 + 10.0 * q * (3.0 * center * center - 1.0),
            i < last - 1 ? -1.0 + q * (3.0 * right * right - 1.0) : 0.0,
            -f
        };
        residual = fmax(residual, fabs(f));
    }
    return residual;
}

static void cyclic_reduction(Row *rows, double *delta, int n)
{
    int top = 1;
    while (top <= n / 2)
        top *= 2;

    #pragma omp parallel
    {
        // Оставляем каждое второе уравнение и исключаем его соседей.
        for (int step = 1; step < top; step *= 2) {
            #pragma omp for schedule(static)
            for (int i = 2 * step; i <= n; i += 2 * step) {
                Row *center = &rows[i];
                Row left = rows[i - step];
                double factor = center->left / left.diagonal;
                center->left = -factor * left.left;
                center->diagonal -= factor * left.right;
                center->rhs -= factor * left.rhs;
                if (i + step <= n) {
                    Row right = rows[i + step];
                    factor = center->right / right.diagonal;
                    center->right = -factor * right.right;
                    center->diagonal -= factor * right.left;
                    center->rhs -= factor * right.rhs;
                }
            }
        }

        // Возвращаем исключённые неизвестные от крупного шага к мелкому.
        for (int step = top; step >= 1; step /= 2) {
            #pragma omp for schedule(static)
            for (int i = step; i <= n; i += 2 * step) {
                double rhs = rows[i].rhs;
                if (i > step)
                    rhs -= rows[i].left * delta[i - step];
                if (i + step <= n)
                    rhs -= rows[i].right * delta[i + step];
                delta[i] = rhs / rows[i].diagonal;
            }
        }
    }
}

static int write_solution(const char *path, const double *y, int last, double h)
{
    FILE *out = fopen(path, "w");
    if (!out) {
        perror(path);
        return 0;
    }
    fputs("x,y\n", out);
    for (int i = 0; i <= last && !ferror(out); ++i)
        fprintf(out, "%.17g,%.17g\n", i == last ? 10.0 : -10.0 + i * h, y[i]);
    int failed = ferror(out);
    if (fclose(out) == EOF || failed) {
        fprintf(stderr, "Could not write %s\n", path);
        return 0;
    }
    return 1;
}

int main(int argc, char *argv[])
{
    if (argc != 4 && argc != 5) {
        fprintf(stderr, "Usage: %s A POINTS_PER_THREAD THREADS [SOLUTION.csv]\n", argv[0]);
        return EXIT_FAILURE;
    }
    char *end;
    errno = 0;
    double a = strtod(argv[1], &end);
    int points = read_int(argv[2], 400, 4000);
    int threads = read_int(argv[3], 1, 256);
    if (errno || end == argv[1] || *end || !(a >= 100 && a <= 1e6) || !points || !threads) {
        fputs("Expected A in [100, 1000000], 400-4000 points per thread and 1-256 threads\n", stderr);
        return EXIT_FAILURE;
    }
    int last = points * threads - 1;
    double h = 20.0 / last;
    double scaled_h = h * sqrt(a);
    if (scaled_h > 0.1) {
        fprintf(stderr, "h*sqrt(A) = %.6g; increase points or threads to reach 0.1\n", scaled_h);
        return EXIT_FAILURE;
    }

    double *y = malloc((size_t)(last + 1) * sizeof *y);
    double *delta = malloc((size_t)(last + 1) * sizeof *delta);
    Row *rows = malloc((size_t)(last + 1) * sizeof *rows);
    int ok = 0;
    if (!y || !delta || !rows) {
        fputs("Cannot allocate grid\n", stderr);
        goto cleanup;
    }

    omp_set_dynamic(0);
    omp_set_num_threads(threads);
    int actual = 0;
    double boundary = sqrt(2.0);
    #pragma omp parallel
    {
        #pragma omp single nowait
        actual = omp_get_num_threads();
        #pragma omp for schedule(static)
        for (int i = 0; i <= last; ++i)
            y[i] = i == 0 || i == last ? boundary : 1.0;
    }
    if (actual != threads) {
        fprintf(stderr, "OpenMP supplied %d threads, requested %d\n", actual, threads);
        goto cleanup;
    }

    const double tolerance = 1e-12;
    double q = scaled_h * scaled_h / 12.0;
    double change = INFINITY, residual = INFINITY;
    double start = wall_time();
    int iterations;
    for (iterations = 0; iterations < 30; ++iterations) {
        residual = linearize(y, rows, last, q);
        if (change <= tolerance && residual <= tolerance)
            break;
        cyclic_reduction(rows, delta, last - 1);
        change = 0.0;
        #pragma omp parallel for schedule(static) reduction(max:change)
        for (int i = 1; i < last; ++i) {
            y[i] += delta[i];
            change = fmax(change, isfinite(delta[i]) ? fabs(delta[i]) : INFINITY);
        }
        if (!isfinite(change))
            break;
    }
    double seconds = wall_time() - start;
    if (iterations == 30 || !(change <= tolerance && residual <= tolerance)) {
        fputs("Newton iteration did not converge\n", stderr);
        goto cleanup;
    }

    ok = argc == 4 || write_solution(argv[4], y, last, h);
    if (ok) {
        double center = (y[last / 2] + y[(last + 1) / 2]) / 2.0;
        printf("%.10g,%d,%d,%d,%.12g,%.12g,%d,%.16g,%.6g,%.12g\n",
               a, threads, points, last + 1, h, scaled_h, iterations, center, residual, seconds);
    }

cleanup:
    free(rows);
    free(delta);
    free(y);
    return ok ? EXIT_SUCCESS : EXIT_FAILURE;
}
