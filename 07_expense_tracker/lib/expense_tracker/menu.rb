# frozen_string_literal: true

module ExpenseTracker
  # Консольне меню. input/output передаються ззовні — меню можна тестувати без консолі.
  class Menu
    ITEMS = {
      "1" => ["Додати витрату", :add_expense],
      "2" => ["Переглянути всі витрати", :show_all],
      "3" => ["Фільтр за категорією та періодом", :filter],
      "4" => ["Видалити витрату за id", :delete_expense],
      "5" => ["Статистика", :show_statistics],
      "6" => ["Імпорт витрат із JSON-файла", :import],
      "0" => ["Завершити роботу", nil]
    }.freeze
    YES = %w[y yes т так].freeze

    # Кінець введення (Ctrl+D) — окремий сигнал, щоб коректно вийти з меню.
    class EndOfInput < StandardError; end

    attr_reader :ledger

    def initialize(ledger:, data_path:, input: $stdin, output: $stdout)
      @ledger = ledger
      @data_path = data_path
      @input = input
      @output = output
    end

    def run
      loop do
        print_menu
        choice = ask("Ваш вибір: ")
        break if choice == "0"

        _title, action = ITEMS[choice]
        if action
          handle_errors { send(action) }
        else
          say "Невідома команда «#{choice}». Введіть число від 0 до 6."
        end
      end
    rescue EndOfInput
      say ""
    ensure
      say "Роботу завершено."
    end

    private

    def print_menu
      say "\n=== ExpenseTracker (#{@ledger.size} записів, #{Money.format(@ledger.total)}) ==="
      ITEMS.each { |key, (title, _action)| say "#{key}. #{title}" }
    end

    # Помилки введення/імпорту/збереження: повідомлення і повернення в меню.
    def handle_errors
      yield
    rescue InputError, ReadError, DataError => e
      say "Помилка: #{e.message}"
    rescue WriteError => e
      say "Помилка: #{e.message}. Зміни НЕ збережено, попередній стан відновлено."
    end

    def add_expense
      date = ask_valid("Дата (YYYY-MM-DD, Enter — сьогодні): ") do |text|
        text.empty? ? Date.today : Expense.parse_date(text)
      end
      amount = ask_valid("Сума в копійках (12550 = 125.50 грн): ") { |text| Expense.parse_amount(text) }
      category = ask_valid("Категорія (#{CATEGORIES.join('/')}): ") { |text| Expense.parse_category(text) }
      description = ask_valid("Опис: ") { |text| Expense.parse_description(text) }

      new_ledger, expense = @ledger.add(date: date, amount_in_kopecks: amount, category: category, description: description)
      commit(new_ledger, "Додано витрату ##{expense.id} на #{Money.format(expense.amount_in_kopecks)}.")
    end

    def show_all = say(Report.table(@ledger.expenses))

    def filter
      category = ask_valid("Категорія (Enter — усі): ") { |text| text.empty? ? nil : Expense.parse_category(text) }
      from = ask_valid("Від дати YYYY-MM-DD (Enter — без обмеження): ") { |text| optional_date(text) }
      to = ask_valid("До дати YYYY-MM-DD (Enter — без обмеження): ") { |text| optional_date(text) }
      say Report.table(@ledger.filter(category: category, from: from, to: to))
    end

    def delete_expense
      return say("Список порожній — видаляти нічого.") if @ledger.empty?

      expense = @ledger.fetch(ask("id витрати: "))
      say Report.table([expense]).lines.first(2).join
      return say("Видалення скасовано.") unless YES.include?(ask("Видалити? (y/n): ").downcase)

      commit(@ledger.delete(expense.id), "Витрату ##{expense.id} видалено.")
    end

    def show_statistics = say(Report.statistics(@ledger))

    def import
      path = ask("Шлях до JSON-файла: ")
      raise InputError, "шлях не може бути порожнім" if path.empty?

      imported = JsonStore.load_import(File.expand_path(path))
      return say("У файлі немає записів — нічого імпортувати.") if imported.empty?

      first_id = @ledger.next_id
      commit(@ledger.import(imported),
             "Імпортовано записів: #{imported.size} (нові id #{first_id}–#{first_id + imported.size - 1}).")
    end

    # Спершу зберігаємо файл, і лише після успіху оновлюємо стан у пам'яті.
    def commit(new_ledger, message)
      JsonStore.save(new_ledger, @data_path)
      @ledger = new_ledger
      say "#{message} Збережено у #{@data_path}"
    end

    def optional_date(text) = text.empty? ? nil : Expense.parse_date(text)

    # Повторює питання, доки значення не пройде перевірку; помилку пояснює.
    def ask_valid(prompt)
      loop do
        return yield(ask(prompt))
      rescue InputError => e
        say "  #{e.message}. Спробуйте ще раз."
      end
    end

    def ask(prompt)
      @output.print prompt
      line = @input.gets
      raise EndOfInput if line.nil?

      line.strip
    end

    def say(text)
      @output.puts text
    end
  end
end
