# frozen_string_literal: true

module ExpenseTracker
  # Текстові таблиці та статистика. Лише формує рядки — друкує меню.
  module Report
    module_function

    def table(expenses)
      return "Витрат не знайдено.\nСума: #{Money.format(0)}" if expenses.empty?

      header = format("%<id>4s  %<date>-10s  %<amount>14s  %<category>-13s  %<desc>s",
                      id: "id", date: "Дата", amount: "Сума", category: "Категорія", desc: "Опис")
      rows = expenses.map do |expense|
        format("%<id>4d  %<date>-10s  %<amount>14s  %<category>-13s  %<desc>s",
               id: expense.id, date: expense.date.iso8601, amount: Money.format(expense.amount_in_kopecks),
               category: expense.category, desc: expense.description)
      end
      total = expenses.sum(&:amount_in_kopecks)
      [header, *rows, "Разом: #{expenses.size} шт., #{Money.format(total)}"].join("\n")
    end

    def statistics(ledger)
      return "Витрат ще немає.\nЗагальна сума: #{Money.format(0)}" if ledger.empty?

      stats = ledger.statistics
      largest = stats[:largest]
      lines = [
        "Кількість витрат: #{stats[:count]}",
        "Загальна сума: #{Money.format(stats[:total])}",
        "Середня витрата: #{Money.format(stats[:average])}",
        "Найбільша витрата: ##{largest.id} #{largest.date.iso8601} #{Money.format(largest.amount_in_kopecks)} " \
        "(#{largest.category}, #{largest.description})",
        "",
        "За категоріями:"
      ]
      stats[:by_category].each do |category, sum|
        share = stats[:total].zero? ? 0 : (sum * 100.0 / stats[:total]).round(1)
        lines << format("  %<cat>-13s %<sum>14s  %<share>5.1f %%", cat: category, sum: Money.format(sum), share: share)
      end
      lines << "" << "За місяцями:"
      stats[:by_month].sort.each { |month, sum| lines << format("  %<m>s  %<sum>14s", m: month, sum: Money.format(sum)) }
      lines.join("\n")
    end
  end
end
