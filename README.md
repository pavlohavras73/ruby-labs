# Практичні завдання з Ruby

[![tests](https://github.com/pavlohavras73/ruby-labs/actions/workflows/tests.yml/badge.svg)](https://github.com/pavlohavras73/ruby-labs/actions/workflows/tests.yml)

**Студент:** Гаврась Павло (Pavlo Havras), група КС-31  
**Викладач:** Богдан Паршенцев (Bohdan Parshentsev)  
**Середовище виконання:** Ruby 3.2+ (перевірено на 3.2.3 і 3.4.10; без сторонніх гемів, для тестів — Minitest)

---

## Структура проєкту

```text
ruby-labs/
├── 01_word_stats.rb          # Завдання 1: Статистика слів у тексті
├── 02_guess_number.rb        # Завдання 2: Гра «Вгадай число»
├── 03_rock_paper_scissors.rb # Завдання 3: Гра «Камінь, ножиці, папір»
├── 04_raisin_cake.rb         # Завдання 4: Розрізання пирога з родзинками (Cut the cake)
├── 05_sudoku.rb              # Завдання 5: Гра «Судоку 4×4» з підказками та скасуванням
├── 06_sea_battle.rb          # Завдання 6: Гра «Морський бій» (точка входу)
├── sea_battle/               # Модулі гри «Морський бій» (класи поля, кораблів, гри, меню…)
├── 09_orders.rb              # Завдання 9: Обробка замовлень (Block, Proc, Lambda, знижки, статистика)
├── 10_user_validation.rb     # Завдання 10: Універсальна валідація користувачів (замикання, умовні правила)
├── 11_event_bus.rb           # Завдання 11: EventBus (підписки, middleware, фільтри, помилки, rate limiter)
├── test/                     # Набір модульних тестів (Minitest)
│   ├── all_tests.rb          # Запуск усіх тестів однією командою
│   ├── test_01_word_stats.rb
│   ├── test_02_guess_number.rb
│   ├── test_03_rock_paper_scissors.rb
│   ├── test_04_raisin_cake.rb
│   ├── test_05_sudoku.rb
│   ├── test_06_sea_battle.rb
│   ├── test_09_orders.rb
│   ├── test_10_user_validation.rb
│   └── test_11_event_bus.rb
└── README.md                 # Документація та інструкція із запуску
```

---

## Запуск завдань

Кожен файл запускається з кореня репозиторію:

```bash
git clone https://github.com/pavlohavras73/ruby-labs.git
cd ruby-labs
```

### 1. Статистика слів (`01_word_stats.rb`)
```bash
ruby 01_word_stats.rb
```
Або через передачу рядка:
```bash
printf "Ruby is fun and ruby is powerful\n" | ruby 01_word_stats.rb
```

### 2. Гра «Вгадай число» (`02_guess_number.rb`)
```bash
ruby 02_guess_number.rb
```
- Комп'ютер загадує число від 1 до 100.
- Програма підказує «більше», «менше» або «вгадано».
- Ведеться підрахунок спроб. Перевіряється некоректне введення (порожній рядок, не ціле число, число поза межами 1..100).

### 3. Гра «Камінь, ножиці, папір» (`03_rock_paper_scissors.rb`)
```bash
ruby 03_rock_paper_scissors.rb
```
- Вибір ходу: `1` (Камінь), `2` (Ножиці), `3` (Папір) або введенням тексту (`камінь`, `ножиці`, `папір`).
- Вихід з гри: `0`, `вихід` або `exit`.
- Правила збережені в структурі `Hash` (`RULES = { rock: :scissors, ... }`) без каскадних `if`.
- Поточна статистика виводиться після **кожного** раунду, а також у фінальному підсумку.

### 4. Пиріг з родзинками (`04_raisin_cake.rb`)
```bash
ruby 04_raisin_cake.rb
```
- Запускає демонстрацію розрізання для обох прикладів із завдання (приклад 1: 4 горизонтальні смуги; приклад 2: форма 2×6 та три 6×2).
- Метод `cut(cake)` реалізований через бектрекінг: обхід першої незайнятої клітинки зверху-зліва та перебір прямокутників потрібної площі (де рівно одна родзинка), **ширші варіанти перевіряються першими**.
- Підтримує як латинську `o`, так і кириличну `о`, коректно видаляє зайві пробіли з опечаток умови.

### 5. Гра «Судоку 4×4» (`05_sudoku.rb`)
```bash
ruby 05_sudoku.rb
```
- Поле 4×4 з блоками 2×2, задане в коді з гарантованим єдиним розв'язком.
- Введення ходу: `<рядок> <стовпець> <число>` (наприклад: `1 2 4`).
- Перевірка правил: унікальність у рядку, стовпці та блоці 2×2.
- Заборона зміни початкових чисел із поясненням причини.
- Додаткові команди:
  - `u` / `undo` — скасування останнього ходу.
  - `h` / `hint` — отримання підказки (знаходить порожню клітинку та пропонує число з правильного розв'язку).
  - `s` / `stats` — перегляд статистики успішних ходів, помилок і скасувань.
  - `q` / `exit` — вихід з гри.

### 6. Гра «Морський бій» (`06_sea_battle.rb`)
```bash
ruby 06_sea_battle.rb
```
- Меню: `1` — нова гра, `2` — правила, `3` — статистика, `0` — вихід.
- Поле 10×10 (стовпці A–J, рядки 1–10). На екрані два поля: своє (видно кораблі) і поле комп'ютера (видно лише влучання `X` і промахи `•`).
- Флот розставляється автоматично: 1×4, 2×3, 3×2, 4×1. Кораблі не перетинаються і не торкаються, навіть по діагоналі.
- Постріл — координата на кшталт `B7` або `J10`. Після пострілу гра повідомляє: промах, влучання або «корабель знищено». Влучили — стріляєте ще раз.
- Комп'ютер стріляє лише в нові клітинки: спочатку випадково, після влучання добиває корабель уздовж лінії.
- Некоректні координати, повторний постріл, порожній рядок, кінець введення і Ctrl+C не завершують програму аварійно.
- Статистика перемог і поразок зберігається між запусками у файлі `~/.sea_battle_stats.json`.

Структура коду (модуль `SeaBattle`, файли підключаються через `require_relative`):

| Файл | Що в ньому |
|---|---|
| `sea_battle/errors.rb` | власні помилки: `SeaBattle::Error` → `InvalidCoordinateError`, `AlreadyShotError`, `PlacementError` |
| `sea_battle/coordinate.rb` | клас `Coordinate`: розбір «A5» з `raise InvalidCoordinateError`, сусідні клітинки |
| `sea_battle/ship.rb` | клас `Ship`: клітинки, влучання, `sunk?` |
| `sea_battle/board.rb` | клас `Board`: розстановка флоту, перевірка правил, обробка пострілу |
| `sea_battle/computer_player.rb` | клас `ComputerPlayer`: вибір пострілу без повторів |
| `sea_battle/statistics.rb` | клас `Statistics`: перемоги/поразки, збереження в JSON |
| `sea_battle/renderer.rb` | клас `Renderer`: виведення двох полів |
| `sea_battle/game.rb` | клас `Game`: партія, ходи, `rescue` помилок введення |
| `sea_battle/menu.rb` | клас `Menu`: головне меню |

### 9. Обробка замовлень (`09_orders.rb`)
```bash
ruby 09_orders.rb
```
- Замовлення: `id`, `customer`, `amount`, `status` (`paid`/`pending`/`cancelled`), `category` (`books`/`electronics`/`clothing`); `Orders.build` перевіряє поля і заморожує запис. Гроші — **цілі копійки** (Integer, без Float), як на лекції 16.11; знижка округлюється до копійки через `Rational`.
- `filter_orders(orders) { |order| ... }` — умова фільтрації передається **блоком**.
- Знижки — три **Lambda** (`OVER_1000` 10 %, `BOOKS` 5 %, `ELECTRONICS` 15 %), створені фабрикою-**замиканням** `discount_rule(percent) { |order| ... }`.
- `apply_discount(order, rule)` повертає **нову копію** замовлення (`amount`, `discount_percent`), оригінал не змінюється; `best_discount` обирає найвигідніше правило.
- `process_orders(orders, operation)` приймає **Proc** (`Orders::DESCRIBE` — опис рядком).
- `statistics(orders)` — кількість усіх і оплачених, сума та середня вартість оплачених (`select` → `map` → `reduce`).

### 10. Валідація користувачів (`10_user_validation.rb`)
```bash
ruby 10_user_validation.rb
```
- Правило — **Lambda**, що повертає текст помилки або `nil`: `NAME` (3–30 символів), `AGE` (ціле 18–100), `EMAIL`, пароль = три правила (довжина ≥ 8, цифра, велика літера).
- `validate(value, rules)` перевіряє **всі** правила (не зупиняється на першій помилці) і повертає масив повідомлень.
- `create_min_length_validator(length)` — **замикання**, що зберігає `length`.
- `validate_user(user, validators)` повертає Hash `{ поле => [помилки] }`; значенням у `validators` може бути масив правил або Lambda від усього користувача — так зроблена **умовна валідація**: молодше 21 року `parent_email` обов'язковий.
- `process_users(users) { |user| ... }` передає кожного користувача в **блок**; звіт друкує **Proc** `PRINT_REPORT` (`process_users(users, &PRINT_REPORT)`).

### 11. EventBus (`11_event_bus.rb`)
```bash
ruby 11_event_bus.rb
```
- `subscribe(event) { |payload| ... }` → унікальний ID; `publish(event, payload)` викликає обробників у порядку реєстрації; `unsubscribe(event, id)`.
- `use(middleware)` — Proc/Lambda `(payload, next_handler)`: може змінити дані, передати далі або зупинити обробку; порядок `use` зберігається.
- `add_filter(event, predicate)` — Lambda; якщо хоч один фільтр повернув `false`, подія відхиляється. `EventBus::ANY_EVENT` — фільтр для всіх подій.
- `on_error { |event, error, subscriber_id| ... }` — помилка одного підписника не зупиняє інших.
- `EventBus.create_rate_limiter(limit)` — Lambda із внутрішнім лічильником (**замикання**): не більше `limit` публікацій.
- `stats` — опубліковані події, успішні виклики, помилки, відхилені, розподіл за подіями; рахується методами **Enumerable** журналу `EventLog` (`include Enumerable`). Глобальних змінних немає.

---

## Запуск тестів (Minitest)

Усі тести написані з використанням стандартної бібліотеки `Minitest` і проходять без попереджень (`ruby -w`). Вони автоматично запускаються на GitHub Actions (Ruby 3.2 і 3.4) після кожного push.

### Запуск усіх тестів разом:
```bash
ruby -w test/all_tests.rb
```

### Запуск окремих тестових файлів:
```bash
ruby -w test/test_01_word_stats.rb
ruby -w test/test_02_guess_number.rb
ruby -w test/test_03_rock_paper_scissors.rb
ruby -w test/test_04_raisin_cake.rb
ruby -w test/test_05_sudoku.rb
ruby -w test/test_06_sea_battle.rb
ruby -w test/test_09_orders.rb
ruby -w test/test_10_user_validation.rb
ruby -w test/test_11_event_bus.rb
```
