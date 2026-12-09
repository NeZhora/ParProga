# Параллельное программирование. Второй семестр

Откройте PowerShell в корне ParProga. Каждый сценарий собирает выбранную программу и выводит результат в терминал. Лабораторные сохраняют табличные данные в CSV в папке `build-local`.

| Работа | Команда для Windows | Результат в терминале |
| --- | --- | --- |
| [Вводные задачи OpenMP](IntroOpenMP/README.md) | `.\SEM2\IntroOpenMP\run_omp_hello.cmd` | Номера потоков. Команды для суммы и счётчика есть в README работы. |
| [Лаба 1. Матрицы](lab_1/README.md) | `.\SEM2\lab_1\run_matmul.cmd` | Проверка матриц из единиц и времена четырёх методов. |
| [Лаба 2. OpenMP](lab_2/README.md) | `.\SEM2\lab_2\run_loops.cmd` | Замеры эталона и 2ж. |
| [Лаба 2. MPI](lab_2/README.md) | `.\SEM2\lab_2\run_loops_mpi.cmd` | Замеры эталона, 1ж и 3ж. |
| [Лаба 3. Вариант В4](lab_3/README.md) | `.\SEM2\lab_3\run_numerov.cmd` | Сетка, число итераций и невязка для пяти значений параметра. |

[Требования к инструментам](../README.md#сборка-на-другом-пк) · [PDF для защиты](reports/) · [План сдачи](../План%20сдачи.md)

## Лабораторная 1. Умножение матриц

После прогона возьмите `build-local/matmul.csv`. Для графиков нужны Python и Matplotlib.

```powershell
python .\SEM2\plot_benchmarks.py matrix .\build-local\matmul.csv --out .\build-local\plots-matrix
```

В папке появятся графики времени, ускорения и эффективности.

## Лабораторная 2. Распараллеливание циклов

Запустите OpenMP и MPI по отдельности, затем передайте оба CSV скрипту графиков.

```powershell
python .\SEM2\plot_benchmarks.py loops .\build-local\loops-omp.csv .\build-local\loops-mpi.csv --out .\build-local\plots-loops
```

Графики сравнивают ускорение и эффективность для 1, 2 и 4 исполнителей.

## Лабораторная 3. Краевая задача, тяжёлый вариант В4

В `build-local/numerov.csv` сохраняется сводка из терминала. Для профиля решения откройте `numerov-<a>.csv` с колонками `x` и `y`, например `build-local/numerov-1000.csv`.
