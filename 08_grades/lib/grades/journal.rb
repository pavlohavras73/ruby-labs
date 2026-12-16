# frozen_string_literal: true

module Grades
  # Журнал оцінок. Незмінний: add / update / delete повертають НОВИЙ журнал,
  # тож якщо збереження у файл не вдалося, старий стан лишається в пам'яті.
  class Journal
    include Enumerable

    attr_reader :records

    def initialize(records = [])
      @records = records.sort_by { |record| [record.name.downcase, record.subject.downcase] }.freeze
      freeze
    end

    def each(&) = records.each(&)

    def size = records.size

    def empty? = records.empty?

    # Номери записів для меню — з 1, у порядку виведення.
    def fetch(number)
      index = Integer(number.to_s.strip, 10) - 1
      raise InputError, "Немає запису з номером #{index + 1}" unless index.between?(0, size - 1)

      records[index]
    rescue ArgumentError
      raise InputError, "Номер запису має бути цілим числом, отримано #{number.inspect}"
    end

    def add(record) = Journal.new(records + [record])

    def update(number, grade)
      old = fetch(number)
      Journal.new(records.map { |record| record.equal?(old) ? record.with_grade(grade) : record })
    end

    def delete(number)
      old = fetch(number)
      Journal.new(records.reject { |record| record.equal?(old) })
    end

    # Середній бал кожного студента: { "Ivan" => 81.5, ... }.
    def student_averages = averages_by(&:name)

    # Середній бал за кожним предметом.
    def subject_averages = averages_by(&:subject)

    # Студенти з найвищим і найнижчим середнім (усі, якщо бал однаковий).
    def best_students = extreme_students(:max)

    def worst_students = extreme_students(:min)

    # Пошук без урахування регістру, за частиною імені.
    def find_by_name(query)
      needle = query.to_s.strip.downcase
      raise InputError, "Введіть ім'я для пошуку" if needle.empty?

      select { |record| record.name.downcase.include?(needle) }
    end

    private

    def averages_by(&key)
      group_by(&key).transform_values { |group| (group.sum(&:grade).to_f / group.size).round(2) }
    end

    def extreme_students(kind)
      averages = student_averages
      return {} if averages.empty?

      target = averages.values.public_send(kind)
      averages.select { |_name, average| average == target }
    end
  end
end
