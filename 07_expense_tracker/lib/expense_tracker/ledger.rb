# frozen_string_literal: true

module ExpenseTracker
  # Список витрат. Незмінний: add / delete / import повертають НОВИЙ Ledger,
  # тож при невдалому збереженні попередній стан у пам'яті лишається.
  class Ledger
    include Enumerable

    attr_reader :expenses

    def initialize(expenses = [])
      duplicates = expenses.map(&:id).tally.select { |_id, count| count > 1 }.keys
      raise DataError, "Повторювані id: #{duplicates.join(', ')}" unless duplicates.empty?

      @expenses = expenses.sort_by { |expense| [expense.date, expense.id] }.freeze
      freeze
    end

    def each(&) = expenses.each(&)

    def size = expenses.size

    def empty? = expenses.empty?

    def next_id = (expenses.map(&:id).max || 0) + 1

    # Ручне додавання: id генерує програма.
    def add(date:, amount_in_kopecks:, category:, description:)
      expense = Expense.build(id: next_id, date: date, amount_in_kopecks: amount_in_kopecks,
                              category: category, description: description)
      [Ledger.new(expenses + [expense]), expense]
    end

    # Імпорт: усі записи отримують нові id після найбільшого наявного — конфліктів не буде.
    def import(new_expenses)
      start = next_id
      renumbered = new_expenses.each_with_index.map { |expense, index| expense.with(id: start + index) }
      Ledger.new(expenses + renumbered)
    end

    def find(id) = expenses.find { |expense| expense.id == id }

    def fetch(raw_id)
      id = Integer(raw_id.to_s.strip, 10)
      find(id) || raise(InputError, "Витрати з id #{id} немає")
    rescue ArgumentError
      raise InputError, "id має бути цілим числом, отримано #{raw_id.inspect}"
    end

    def delete(id) = Ledger.new(expenses.reject { |expense| expense.id == id })

    # Фільтр за категорією та/або періодом (nil — без обмеження).
    def filter(category: nil, from: nil, to: nil)
      raise InputError, "Початкова дата #{from} пізніша за кінцеву #{to}" if from && to && from > to

      select do |expense|
        (category.nil? || expense.category == category) &&
          (from.nil? || expense.date >= from) &&
          (to.nil? || expense.date <= to)
      end
    end

    def total = sum(&:amount_in_kopecks)

    def statistics
      {
        count: size,
        total: total,
        average: empty? ? 0 : (total / size.to_r).round,
        by_category: CATEGORIES.to_h { |category| [category, select { |e| e.category == category }.sum(&:amount_in_kopecks)] },
        largest: max_by(&:amount_in_kopecks),
        by_month: group_by { |expense| expense.date.strftime("%Y-%m") }.transform_values { |list| list.sum(&:amount_in_kopecks) }
      }
    end
  end
end
