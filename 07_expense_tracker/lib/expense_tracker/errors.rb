# frozen_string_literal: true

module ExpenseTracker
  # Базовий клас помилок застосунку (від StandardError, не від Exception).
  class Error < StandardError; end

  # Файл не вдалося прочитати (немає прав, каталог, відсутній файл імпорту).
  class ReadError < Error; end

  # Файл прочитано, але вміст некоректний (порожній, не JSON, погані записи).
  class DataError < Error; end

  # Не вдалося зберегти зміни.
  class WriteError < Error; end

  # Некоректне введення користувача.
  class InputError < Error; end
end
