# frozen_string_literal: true

require "date"

module ExpenseTracker
  CATEGORIES = %w[food transport study entertainment other].freeze
  MAX_DESCRIPTION = 200

  # Одна витрата. Data — незмінний об'єкт.
  Expense = Data.define(:id, :date, :amount_in_kopecks, :category, :description) do
    # Створює витрату з сирих значень (рядки з консолі або значення з JSON) з перевіркою.
    # strict: true — для JSON: типи мають бути точними (id і сума — Integer, а не "12").
    def self.build(id:, date:, amount_in_kopecks:, category:, description:, strict: false)
      new(id: parse_id(id),
          date: parse_date(date),
          amount_in_kopecks: parse_amount(amount_in_kopecks, strict: strict),
          category: parse_category(category),
          description: parse_description(description))
    end

    def self.parse_id(value)
      raise InputError, "id має бути додатним цілим числом, отримано #{value.inspect}" unless value.is_a?(Integer) && value.positive?

      value
    end

    # Реальна календарна дата у форматі YYYY-MM-DD (2026-02-30 — помилка).
    def self.parse_date(value)
      return value if value.is_a?(Date)

      text = value.to_s.strip
      match = text.match(/\A(\d{4})-(\d{2})-(\d{2})\z/)
      raise InputError, "Дата має бути у форматі YYYY-MM-DD, отримано #{value.inspect}" unless match

      year, month, day = match.captures.map(&:to_i)
      raise InputError, "Такої дати не існує: #{text}" unless Date.valid_date?(year, month, day)

      Date.new(year, month, day)
    end

    # Додатне ціле число копійок. Явна перевірка, а не to_i ("abc".to_i == 0).
    def self.parse_amount(value, strict: false)
      amount = if value.is_a?(Integer) then value
               elsif strict then raise InputError, "amount_in_kopecks має бути цілим числом, отримано #{value.inspect}"
               else Integer(value.to_s.strip, 10)
               end
      raise InputError, "Сума має бути додатною, отримано #{amount}" unless amount.positive?

      amount
    rescue ArgumentError
      raise InputError, "Сума — ціле число копійок (наприклад, 12550), отримано #{value.inspect}"
    end

    def self.parse_category(value)
      category = value.to_s.strip.downcase
      return category if CATEGORIES.include?(category)

      raise InputError, "Категорія має бути однією з: #{CATEGORIES.join(', ')}; отримано #{value.inspect}"
    end

    def self.parse_description(value)
      raise InputError, "Опис має бути текстом" unless value.is_a?(String)

      text = value.strip
      raise InputError, "Опис не може бути порожнім" if text.empty?
      raise InputError, "Опис довший за #{MAX_DESCRIPTION} символів (#{text.length})" if text.length > MAX_DESCRIPTION

      text
    end

    def to_h_for_json
      { "id" => id, "date" => date.iso8601, "amount_in_kopecks" => amount_in_kopecks,
        "category" => category, "description" => description }
    end
  end
end
