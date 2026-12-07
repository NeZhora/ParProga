#ifndef SEM2_WALL_TIME_H
#define SEM2_WALL_TIME_H

#ifdef _WIN32
#include <windows.h>
#else
#include <omp.h>
#endif

static inline double wall_time(void)
{
#ifdef _WIN32
    static LARGE_INTEGER frequency;
    LARGE_INTEGER now;
    if (!frequency.QuadPart)
        QueryPerformanceFrequency(&frequency);
    QueryPerformanceCounter(&now);
    return (double)now.QuadPart / frequency.QuadPart;
#else
    return omp_get_wtime();
#endif
}

#endif
