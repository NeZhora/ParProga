# ParProga. Запуск на Windows

Откройте папку проекта в Zed и запустите нужную команду в PowerShell из корня проекта. Сценарий собирает и запускает выбранную программу. Результаты и исполняемые файлы находятся в `build-local`.

[План защиты пяти лабораторных](План%20сдачи.md) · [Подробности второго семестра](SEM2/README.md) · [PDF для защиты](SEM2/reports/)

## Первый семестр

| Исходник | Команда |
| --- | --- |
| `mpi_hello.c` | `.\SEM1\IntroMPI\run_mpi_hello.cmd` |
| `mpi_harmonic.c` | `.\SEM1\IntroMPI\run_mpi_harmonic.cmd` |
| `mpi_ring.c` | `.\SEM1\IntroMPI\run_mpi_ring.cmd` |
| `pthread_hello.c` | `.\SEM1\IntroPThreads\run_pthread_hello.cmd` |
| `pthread_harmonic.c` | `.\SEM1\IntroPThreads\run_pthread_harmonic.cmd` |
| `pthread_sequential.c` | `.\SEM1\IntroPThreads\run_pthread_sequential.cmd` |
| `transport_seq.c` | `.\SEM1\lab_1\run_transport_seq.cmd` |
| `transport_mpi.c` | `.\SEM1\lab_1\run_transport_mpi.cmd` |
| `mpi_latency.c` | `.\SEM1\lab_1\run_mpi_latency.cmd` |
| `integralMPI.c` | `.\SEM1\lab_2\run_integralMPI.cmd` |

## Второй семестр

| Исходник | Команда |
| --- | --- |
| `omp_hello.c` | `.\SEM2\IntroOpenMP\run_omp_hello.cmd` |
| `omp_harmonic.c` | `.\SEM2\IntroOpenMP\run_omp_harmonic.cmd` |
| `omp_sequential.c` | `.\SEM2\IntroOpenMP\run_omp_seq.cmd` |
| `matmul.c` | `.\SEM2\lab_1\run_matmul.cmd` |
| `loops.c` | `.\SEM2\lab_2\run_loops.cmd` |
| `loops_mpi.c` | `.\SEM2\lab_2\run_loops_mpi.cmd` |
| `numerov.c` | `.\SEM2\lab_3\run_numerov.cmd` |

Для гармонического ряда можно указать `-N 10`. В последовательном переносе `-Scheme 1`–`-Scheme 5` выбирает разностную схему. По умолчанию запускается левый уголок. В лабораторной по циклам у каждого варианта есть [свой сценарий](SEM2/lab_2/README.md#запуск-на-windows).

## Сборка на другом ПК

GCC x64 с OpenMP и Pthreads ищется в `.tools\mingw64\bin` и в `PATH`. Для задач MPI нужны Microsoft MPI Runtime и SDK. Сценарий ищет их в `.tools\msmpi\Library`, в стандартных папках установки и по переменным `MSMPI_BIN`, `MSMPI_INC` и `MSMPI_LIB64`.
