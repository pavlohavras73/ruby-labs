#!/usr/bin/env ruby
# frozen_string_literal: true

# Точка запуску: друк помилок і exit — тільки тут.
#   ruby 07_expense_tracker/bin/expense_tracker.rb [шлях до JSON із витратами]
# Коди завершення: 0 — успіх, 2 — файл даних порожній/пошкоджений, 3 — помилка читання.
require_relative "../lib/expense_tracker"

data_path = File.expand_path(ARGV.first || "../data/expenses.json", ARGV.first ? Dir.pwd : __dir__)

begin
  ledger, notice = ExpenseTracker::JsonStore.load(data_path)
rescue ExpenseTracker::ReadError => e
  warn "Помилка читання: #{e.message}"
  exit 3
rescue ExpenseTracker::DataError => e
  warn "Помилка даних: #{e.message}"
  warn "Файл не перезаписано. Виправте його або вкажіть інший файл."
  exit 2
end

puts notice if notice
puts "Завантажено витрат: #{ledger.size} (#{data_path})"

begin
  ExpenseTracker::Menu.new(ledger: ledger, data_path: data_path).run
rescue Interrupt
  puts "\nРоботу перервано (Ctrl+C). Усі підтверджені зміни вже збережено."
end
