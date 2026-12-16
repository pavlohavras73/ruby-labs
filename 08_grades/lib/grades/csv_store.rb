# frozen_string_literal: true

require "csv"
require "fileutils"

module Grades
  # Читання й запис журналу у CSV (стандартна бібліотека csv).
  # Нижній рівень: лише повертає дані або піднімає власний виняток — без puts і exit.
  module CsvStore
    HEADERS = %w[name subject grade].freeze

    module_function

    # Повертає [journal, notice]. notice — пояснення, якщо файл відсутній або порожній.
    def load(path)
      return [Journal.new, "Файл #{path} не знайдено — починаємо з порожнього журналу."] unless File.exist?(path)

      text = read(path)
      return [Journal.new, "Файл #{path} порожній — починаємо з порожнього журналу."] if text.strip.empty?

      [Journal.new(parse(text, path)), nil]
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

    def parse(text, path)
      table = CSV.parse(text, headers: true, skip_blanks: true)
      check_headers!(table.headers, path)
      table.each.with_index(2).map do |row, line|
        raise InputError, "очікується 3 значення, знайдено #{row.fields.size}" unless row.fields.size == HEADERS.size

        Record.parse(name: row["name"], subject: row["subject"], grade: row["grade"])
      rescue InputError => e
        raise DataError, "#{path}, рядок #{line}: #{e.message}"
      end
    rescue CSV::MalformedCSVError => e
      raise DataError, "#{path}: пошкоджений CSV (#{e.message})"
    end

    def check_headers!(headers, path)
      actual = headers.compact.map { |header| header.strip.downcase }
      return if actual == HEADERS

      raise DataError, "#{path}: очікувані колонки #{HEADERS.join(',')}, а знайдено #{headers.join(',')}"
    end

    # Атомарний запис: спершу тимчасовий файл, потім rename. Якщо щось піде не так,
    # старий файл лишається цілим.
    def save(journal, path)
      tmp = "#{path}.tmp"
      File.write(tmp, dump(journal), encoding: "UTF-8")
      File.rename(tmp, path)
      journal
    rescue SystemCallError, IOError => e
      FileUtils.rm_f(tmp)
      raise WriteError, "не вдалося зберегти #{path}: #{e.message}"
    end

    def dump(journal)
      CSV.generate do |csv|
        csv << HEADERS
        journal.each { |record| csv << record.to_csv_row }
      end
    end
  end
end
