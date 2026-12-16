# frozen_string_literal: true

module Grades
  MAX_TEXT_LENGTH = 50

  # Один запис журналу: студент, предмет, оцінка (ціле 0..100).
  # Data — незмінний об'єкт, тому «редагування» створює новий запис.
  Record = Data.define(:name, :subject, :grade) do
    # Створює запис із сирих значень (рядки з CSV або з консолі) з перевіркою.
    def self.parse(name:, subject:, grade:)
      new(name: clean_text(name, "Ім'я"), subject: clean_text(subject, "Предмет"), grade: parse_grade(grade))
    end

    def self.clean_text(value, label)
      text = value.to_s.strip
      raise InputError, "#{label} не може бути порожнім" if text.empty?
      raise InputError, "#{label} довше #{MAX_TEXT_LENGTH} символів" if text.length > MAX_TEXT_LENGTH

      text
    end

    # Оцінка перевіряється явно: Integer("85", 10). Не to_i, бо "abc".to_i == 0.
    def self.parse_grade(value)
      grade = value.is_a?(Integer) ? value : Integer(value.to_s.strip, 10)
      raise InputError, "Оцінка повинна бути від 0 до 100, отримано #{grade}" unless grade.between?(0, 100)

      grade
    rescue ArgumentError
      raise InputError, "Оцінка повинна бути цілим числом від 0 до 100, отримано #{value.inspect}"
    end

    def with_grade(grade) = with(grade: self.class.parse_grade(grade))

    def to_csv_row = [name, subject, grade]
  end
end
