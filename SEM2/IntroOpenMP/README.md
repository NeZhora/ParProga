# Вводные задачи по OpenMP

Три программы демонстрируют создание команды потоков, сбор частичных сумм и упорядоченный доступ к общей переменной.

## Запуск на Windows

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

## Что показать в коде

- `omp_hello.c` использует `omp parallel`, `omp_get_thread_num` и `omp_get_num_threads`.
- `omp_harmonic.c` делит диапазон от 1 до `N`. Каждый поток пишет в свою ячейку `parts[tid]`. После барьера поток 0 складывает частичные суммы. Порядок сложения зависит от числа потоков, поэтому последние цифры могут меняться.
- `omp_sequential.c` связывает итерацию с номером потока через `schedule(static, 1)`. Блок `ordered` увеличивает счётчик в порядке итераций.

## Linux и Slurm

Соберите программы из каталога `SEM2/IntroOpenMP`.

```sh
gcc -O2 -Wall -Wextra -fopenmp omp_hello.c -o omp_hello
gcc -O2 -Wall -Wextra -fopenmp omp_harmonic.c -o omp_harmonic
gcc -O2 -Wall -Wextra -fopenmp omp_sequential.c -o omp_sequential
```

Для локального запуска задайте, например, `OMP_NUM_THREADS=4 ./omp_harmonic 10`. На кластере запустите нужный `run_omp_*.sh` через `sbatch`. Результат задания появится в его файле `.out`, ошибки — в `.err`.

[PDF для защиты](../reports/04%20-%20Основы%20OpenMP.pdf)
