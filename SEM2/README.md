# Параллельное программирование. Второй семестр

Откройте PowerShell в корне ParProga. Каждый сценарий собирает выбранную программу и выводит результат в терминал. Замеры сохраняются в `data/` соответствующей лабораторной.

| Работа | Команда для Windows | Результат в терминале |
| --- | --- | --- |
| [Лаба 1. Матрицы](lab_1/README.md) | `.\SEM2\lab_1\run_matmul.cmd` | Проверка матриц из единиц и времена четырёх методов. |
| [Лаба 2. OpenMP](lab_2/README.md) | `.\SEM2\lab_2\run_loops.cmd` | Замеры эталона и 2ж. |
| [Лаба 2. MPI](lab_2/README.md) | `.\SEM2\lab_2\run_loops_mpi.cmd` | Замеры эталона, 1ж и 3ж. |
| [Лаба 3. Вариант В4](lab_3/README.md) | `.\SEM2\lab_3\run_numerov.cmd` | Сетка, число итераций и невязка для пяти значений параметра. |

## Сборка на Windows

Запускайте команды из корня ParProga. Компилятор GCC x64 с OpenMP и POSIX threads ищется в `.tools\mingw64\bin` и в `PATH`. Для MPI нужны Microsoft MPI Runtime и SDK x64. Сценарий ищет их в `.tools\msmpi\Library`, в стандартных папках установки и по переменным `MSMPI_BIN`, `MSMPI_INC` и `MSMPI_LIB64`. Исполняемые файлы сборки находятся в `build-local/`.

Для выполнения ноутбуков можно установить JupyterLab и Matplotlib командой `python -m pip install jupyterlab matplotlib numpy`. Откройте проект командой `python -m jupyterlab`.

Работы первого семестра описаны в [лабе по уравнению переноса](../SEM1/lab_1/README.md) и [лабе по интегрированию](../SEM1/lab_2/README.md).

## Данные и графики

Запустите замеры командой из таблицы, откройте `analysis.ipynb` нужной лабы и выполните все ячейки с ядром Python. Ноутбук читает файлы из `data/`, рассчитывает показатели и строит графики прямо в ячейках. PNG-копии сохраняются в `plots/`. Для повторного построения после клонирования сперва запустите замеры, поскольку каталоги `data/` и `plots/` игнорируются Git.

| Работа | Файлы в `data/` | Ноутбук и отчёт |
| --- | --- | --- |
| Лаба 1. Матрицы | `matmul.csv` | [Графики](lab_1/analysis.ipynb) · [PDF](PRPNT/reports/report1.pdf) |
| Лаба 2. Циклы | `loops-omp.csv`, `loops-mpi.csv`, проверочные матрицы в `results-omp/` и `results-mpi/` | [Графики](lab_2/analysis.ipynb) · [PDF](PRPNT/reports/report2.pdf) |
| Лаба 3. Краевая задача В4 | `numerov.csv`, профили `numerov-<a>.csv` | [Графики](lab_3/analysis.ipynb) · [PDF](PRPNT/reports/report3.pdf) |

## Вводные задачи OpenMP

Три программы демонстрируют создание команды потоков, сбор частичных сумм и упорядоченный доступ к общей переменной.

### Запуск на Windows

Команды выполняются по отдельности в PowerShell из корня ParProga.

```powershell
.\SEM2\IntroOpenMP\run_omp_hello.cmd
.\SEM2\IntroOpenMP\run_omp_harmonic.cmd -N 10
.\SEM2\IntroOpenMP\run_omp_seq.cmd
```

| Программа | Что посмотреть в терминале |
| --- | --- |
| `omp_hello.c` | Четыре строки с номерами от 0 до 3 и размером команды. Порядок строк может меняться. |
| `omp_harmonic.c` | При `N = 10` сумма равна примерно `2.928968253968254`. По умолчанию берётся `N = 10000000`. |
| `omp_sequential.c` | Потоки 0, 1, 2 и 3 по очереди прибавляют единицу к общему счётчику. Итоговая строка — `Final value = 4`. |

### Что показать в коде

- `omp_hello.c` использует `omp parallel`, `omp_get_thread_num` и `omp_get_num_threads`.
- `omp_harmonic.c` делит диапазон от 1 до `N`. Каждый поток пишет в свою ячейку `parts[tid]`. После барьера поток 0 складывает частичные суммы. Порядок сложения зависит от числа потоков, поэтому последние цифры могут меняться.
- `omp_sequential.c` связывает итерацию с номером потока через `schedule(static, 1)`. Блок `ordered` увеличивает счётчик в порядке итераций.

### Linux и Slurm

Соберите программы из каталога `SEM2/IntroOpenMP`.

```sh
gcc -O2 -Wall -Wextra -fopenmp omp_hello.c -o omp_hello
gcc -O2 -Wall -Wextra -fopenmp omp_harmonic.c -o omp_harmonic
gcc -O2 -Wall -Wextra -fopenmp omp_sequential.c -o omp_sequential
```

Для локального запуска задайте, например, `OMP_NUM_THREADS=4 ./omp_harmonic 10`. На кластере запустите нужный `run_omp_*.sh` через `sbatch`. Результат задания появится в его файле `.out`, ошибки — в `.err`.

[PDF для защиты](PRPNT/reports/report0.pdf)
