# frozen_string_literal: true

require "json"
require "fileutils"

module ExpenseTracker
  # Читання/запис витрат у JSON. Нижній рівень: повертає дані або піднімає
  # власний виняток (ReadError / DataError / WriteError) — без puts і exit.
  module JsonStore
    FIELDS = %w[id date amount_in_kopecks category description].freeze

    module_function

    # Основний файл даних:
    #  - відсутній      -> порожній Ledger (і пояснення);
    #  - містить []     -> коректний порожній Ledger;
    #  - порожній / пошкоджений / некоректні записи -> DataError (файл НЕ перезаписується).
    def load(path)
      return [Ledger.new, "Файл #{path} не знайдено — починаємо з порожнього списку."] unless File.exist?(path)

      expenses = parse(read(path), path, require_id: true)
      begin
        [Ledger.new(expenses), nil]
      rescue DataError => e
        raise DataError, "#{path}: #{e.message}"
      end
    end

    # Файл для імпорту: має існувати; id у ньому необов'язкові (програма видасть нові).
    def load_import(path)
      raise ReadError, "файл #{path} не знайдено" unless File.exist?(path)

      parse(read(path), path, require_id: false)
    end

    def read(path)
      File.read(path, encoding: "UTF-8")
    rescue Errno::EACCES
      raise ReadError, "немає прав на читання #{path}"
    rescue Errno::EISDIR
      raise ReadError, "#{path} — це каталог, а не файл"
    rescue SystemCallError => e
      raise ReadError, "не вдалося прочитати #{path}: #{e.message}"
    end

    def parse(text, path, require_id:)
      raise DataError, "#{path}: файл порожній" if text.strip.empty?

      data = JSON.parse(text)
      raise DataError, "#{path}: очікується масив записів [...]" unless data.is_a?(Array)

      data.each_with_index.map { |item, index| build_expense(item, index, path, require_id: require_id) }
    rescue JSON::ParserError
      raise DataError, "#{path}: пошкоджений JSON"
    end

    def build_expense(item, index, path, require_id:)
      raise InputError, "запис має бути об'єктом {...}" unless item.is_a?(Hash)

      required = require_id ? FIELDS : FIELDS - ["id"]
      missing = required - item.keys
      raise InputError, "відсутні поля: #{missing.join(', ')}" unless missing.empty?

      Expense.build(id: require_id ? item["id"] : 1, date: date_string(item["date"]),
                    amount_in_kopecks: item["amount_in_kopecks"], category: item["category"],
                    description: item["description"], strict: true)
    rescue InputError => e
      raise DataError, "#{path}, запис №#{index + 1}: #{e.message}"
    end

    def date_string(value)
      raise InputError, "date має бути рядком YYYY-MM-DD" unless value.is_a?(String)

      value
    end

    # Атомарний запис: тимчасовий файл + rename, щоб не зіпсувати дані при збої.
    def save(ledger, path)
      tmp = "#{path}.tmp"
      File.write(tmp, "#{JSON.pretty_generate(ledger.map(&:to_h_for_json))}\n", encoding: "UTF-8")
      File.rename(tmp, path)
      ledger
    rescue SystemCallError, IOError => e
      FileUtils.rm_f(tmp)
      raise WriteError, "не вдалося зберегти #{path}: #{e.message}"
    end
  end
end
