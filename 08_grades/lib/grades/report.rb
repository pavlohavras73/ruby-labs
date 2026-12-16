# frozen_string_literal: true

module Grades
  # Формування текстових таблиць і статистичного звіту. Лише рядки — друкує bin/.
  module Report
    module_function

    def table(records)
      return "Записів немає." if records.empty?

      lines = records.each_with_index.map do |record, index|
        format("%<n>3d. %<name>-15s %<subject>-15s %<grade>3d", n: index + 1, name: record.name,
                                                              subject: record.subject, grade: record.grade)
      end
      ["  №  #{'Студент'.ljust(15)} #{'Предмет'.ljust(15)} Оцінка", *lines].join("\n")
    end

    def averages(title, averages)
      return "#{title}\n  немає даних" if averages.empty?

      rows = averages.sort_by { |name, average| [-average, name] }
                     .map { |name, average| format("  %<name>-15s %<avg>6.2f", name: name, avg: average) }
      [title, *rows].join("\n")
    end

    def extremes(journal)
      return "Немає даних для порівняння." if journal.empty?

      ["Найвищий середній бал: #{describe(journal.best_students)}",
       "Найнижчий середній бал: #{describe(journal.worst_students)}"].join("\n")
    end

    def describe(students)
      students.map { |name, average| format("%<name>s (%<avg>.2f)", name: name, avg: average) }.join(", ")
    end

    def render(journal, generated_at: Time.now)
      [
        "СТАТИСТИЧНИЙ ЗВІТ ПРО УСПІШНІСТЬ",
        "Сформовано: #{generated_at.strftime('%Y-%m-%d %H:%M')}",
        "Записів: #{journal.size}, студентів: #{journal.student_averages.size}, " \
        "предметів: #{journal.subject_averages.size}",
        "",
        table(journal.records),
        "",
        averages("Середній бал студентів:", journal.student_averages),
        "",
        extremes(journal),
        "",
        averages("Середній бал за предметами:", journal.subject_averages)
      ].join("\n") + "\n"
    end

    def save(journal, path)
      File.write(path, render(journal), encoding: "UTF-8")
      path
    rescue SystemCallError, IOError => e
      raise WriteError, "не вдалося записати звіт #{path}: #{e.message}"
    end
  end
end
