# frozen_string_literal: true

module Grades
  # Базовий клас помилок застосунку (від StandardError, не від Exception).
  class Error < StandardError; end

  # Файл не вдалося прочитати (немає прав, це каталог тощо).
  class ReadError < Error; end

  # Файл прочитано, але дані в ньому некоректні.
  class DataError < Error; end

  # Не вдалося зберегти зміни у файл.
  class WriteError < Error; end

  # Некоректне значення від користувача (ім'я, предмет, оцінка, номер запису).
  class InputError < Error; end
end
