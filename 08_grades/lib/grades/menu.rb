# frozen_string_literal: true

module Grades
  # Інтерактивне консольне меню. Введення/виведення передаються ззовні (input/output),
  # тому меню можна протестувати без справжньої консолі.
  class Menu
    ITEMS = {
      "1" => ["Список усіх студентів та оцінок", :show_all],
      "2" => ["Середній бал кожного студента", :show_student_averages],
      "3" => ["Студенти з найвищим і найнижчим середнім балом", :show_extremes],
      "4" => ["Середній бал за кожним предметом", :show_subject_averages],
      "5" => ["Пошук студента за іменем", :search],
      "6" => ["Сформувати звіт у report.txt", :save_report],
      "7" => ["Додати оцінку", :add_grade],
      "8" => ["Редагувати оцінку", :edit_grade],
      "9" => ["Видалити оцінку", :delete_grade],
      "0" => ["Вихід", nil]
    }.freeze

    attr_reader :journal

    def initialize(journal:, csv_path:, report_path:, input: $stdin, output: $stdout)
      @journal = journal
      @csv_path = csv_path
      @report_path = report_path
      @input = input
      @output = output
    end

    # Головний цикл. Повертається після «0» або кінця введення (Ctrl+D).
    def run
      loop do
        print_menu
        choice = ask("Ваш вибір: ")
        break if choice.nil? || choice == "0"

        _title, action = ITEMS[choice]
        if action
          handle_errors { send(action) }
        else
          say "Невідома команда «#{choice}». Введіть номер від 0 до 9."
        end
      end
      say "До побачення!"
    end

    private

    def print_menu
      say "\n=== Журнал успішності (#{@journal.size} записів) ==="
      ITEMS.each { |key, (title, _action)| say "#{key}. #{title}" }
    end

    # Помилки введення не завершують програму: повідомлення — і назад у меню.
    def handle_errors
      yield
    rescue InputError, WriteError => e
      say "Помилка: #{e.message}"
    end

    def show_all = say(Report.table(@journal.records))

    def show_student_averages = say(Report.averages("Середній бал студентів:", @journal.student_averages))

    def show_subject_averages = say(Report.averages("Середній бал за предметами:", @journal.subject_averages))

    def show_extremes = say(Report.extremes(@journal))

    def search
      found = @journal.find_by_name(ask("Ім'я (або його частина): "))
      return say("Студентів не знайдено.") if found.empty?

      say Report.table(found)
      found.group_by(&:name).each do |name, records|
        average = records.sum(&:grade).to_f / records.size
        say format("Середній бал %<name>s: %<avg>.2f", name: name, avg: average)
      end
    end

    def save_report
      Report.save(@journal, @report_path)
      say "Звіт збережено у #{@report_path}"
    end

    def add_grade
      record = Record.parse(name: ask("Ім'я студента: "), subject: ask("Предмет: "), grade: ask("Оцінка (0–100): "))
      commit(@journal.add(record), "Оцінку додано.")
    end

    def edit_grade
      return say("Журнал порожній.") if @journal.empty?

      show_all
      number = ask("Номер запису для редагування: ")
      say "Поточна оцінка: #{@journal.fetch(number).grade}"
      commit(@journal.update(number, ask("Нова оцінка (0–100): ")), "Оцінку змінено.")
    end

    def delete_grade
      return say("Журнал порожній.") if @journal.empty?

      show_all
      number = ask("Номер запису для видалення: ")
      record = @journal.fetch(number)
      answer = ask("Видалити #{record.name} / #{record.subject} / #{record.grade}? (y/n): ").to_s.downcase
      return say("Видалення скасовано.") unless %w[y yes т так].include?(answer)

      commit(@journal.delete(number), "Оцінку видалено.")
    end

    # Спершу зберігаємо у CSV, і лише після успіху оновлюємо стан у пам'яті.
    # Якщо запис не вдався — WriteError, а @journal лишається попереднім.
    def commit(new_journal, message)
      CsvStore.save(new_journal, @csv_path)
      @journal = new_journal
      say "#{message} Зміни збережено у #{@csv_path}"
    end

    def ask(prompt)
      @output.print prompt
      line = @input.gets
      raise InputError, "введення завершено" if line.nil? && prompt != "Ваш вибір: "

      line&.strip
    end

    def say(text)
      @output.puts text
    end
  end
end
