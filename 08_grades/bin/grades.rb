#!/usr/bin/env ruby
# frozen_string_literal: true

# Точка запуску: тут — і тільки тут — друк помилок і exit з кодом завершення.
#   ruby 08_grades/bin/grades.rb [шлях до CSV]
# Коди завершення: 0 — успіх, 2 — некоректні дані у файлі, 3 — помилка читання.
require_relative "../lib/grades"

csv_path = File.expand_path(ARGV.first || "../data/grades.csv", ARGV.first ? Dir.pwd : __dir__)
report_path = File.join(File.dirname(csv_path), "report.txt")

begin
  journal, notice = Grades::CsvStore.load(csv_path)
rescue Grades::ReadError => e
  warn "Помилка читання: #{e.message}"
  exit 3
rescue Grades::DataError => e
  warn "Помилка даних: #{e.message}"
  warn "Файл не змінено. Виправте його та запустіть програму знову."
  exit 2
end

puts notice if notice
puts "Завантажено записів: #{journal.size} (#{csv_path})"

begin
  Grades::Menu.new(journal: journal, csv_path: csv_path, report_path: report_path).run
rescue Interrupt
  puts "\nРоботу перервано (Ctrl+C). Усі підтверджені зміни вже збережено."
end
