# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "../08_grades/lib/grades"

class TestGrades < Minitest::Test
  SAMPLE = File.expand_path("../08_grades/data/grades.csv", __dir__)

  def setup
    @dir = Dir.mktmpdir
    @journal, = Grades::CsvStore.load(SAMPLE)
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def write(name, text)
    File.join(@dir, name).tap { |path| File.write(path, text) }
  end

  # --- Record: валідація ---

  def test_record_parse_and_strip
    record = Grades::Record.parse(name: " Ivan ", subject: "Math", grade: " 85 ")

    assert_equal ["Ivan", "Math", 85], record.to_csv_row
  end

  def test_grade_must_be_integer_in_range
    assert_equal 0, Grades::Record.parse_grade("0")
    assert_equal 100, Grades::Record.parse_grade(100)
    %w[101 -1 abc 8.5 1e2].each do |bad|
      assert_raises(Grades::InputError, bad) { Grades::Record.parse_grade(bad) }
    end
    assert_raises(Grades::InputError) { Grades::Record.parse_grade("") }
  end

  def test_empty_name_or_subject
    assert_raises(Grades::InputError) { Grades::Record.parse(name: " ", subject: "Math", grade: 1) }
    assert_raises(Grades::InputError) { Grades::Record.parse(name: "Ivan", subject: "", grade: 1) }
  end

  # --- Journal: аналітика ---

  def test_student_averages
    assert_equal({ "Ivan" => 81.5, "Maria" => 93.5, "Oleg" => 67.5 }, @journal.student_averages)
  end

  def test_subject_averages
    assert_equal({ "Math" => 80.67, "Physics" => 81.0 }, @journal.subject_averages)
  end

  def test_best_and_worst
    assert_equal({ "Maria" => 93.5 }, @journal.best_students)
    assert_equal({ "Oleg" => 67.5 }, @journal.worst_students)
  end

  def test_ties_return_all_students
    tied = Grades::Journal.new([Grades::Record.parse(name: "A", subject: "X", grade: 90),
                                Grades::Record.parse(name: "B", subject: "X", grade: 90)])

    assert_equal %w[A B], tied.best_students.keys
  end

  def test_empty_journal_analytics
    empty = Grades::Journal.new

    assert_empty empty.student_averages
    assert_empty empty.best_students
    assert_equal "Записів немає.", Grades::Report.table(empty.records)
  end

  def test_find_by_name_case_insensitive_partial
    assert_equal %w[Maria Maria], @journal.find_by_name("mar").map(&:name)
    assert_empty @journal.find_by_name("Petro")
    assert_raises(Grades::InputError) { @journal.find_by_name("  ") }
  end

  def test_journal_is_immutable
    added = @journal.add(Grades::Record.parse(name: "Anna", subject: "Math", grade: 88))
    updated = @journal.update(1, 99)
    deleted = @journal.delete(1)

    assert_equal 6, @journal.size
    assert_equal 85, @journal.fetch(1).grade
    assert_equal 7, added.size
    assert_equal 99, updated.fetch(1).grade
    assert_equal 5, deleted.size
    assert_predicate @journal, :frozen?
  end

  def test_fetch_validates_number
    ["0", "7", "abc", "", "-1"].each do |bad|
      assert_raises(Grades::InputError, bad) { @journal.fetch(bad) }
    end
  end

  # --- CsvStore: файли ---

  def test_missing_file_gives_empty_journal_with_notice
    journal, notice = Grades::CsvStore.load(File.join(@dir, "none.csv"))

    assert_empty journal
    assert_match(/не знайдено/, notice)
  end

  def test_empty_file_and_header_only
    journal, notice = Grades::CsvStore.load(write("empty.csv", ""))
    assert_empty journal
    assert_match(/порожній/, notice)

    journal, notice = Grades::CsvStore.load(write("header.csv", "name,subject,grade\n"))
    assert_empty journal
    assert_nil notice
  end

  def test_invalid_data_raises_data_error_with_line
    error = assert_raises(Grades::DataError) do
      Grades::CsvStore.load(write("bad.csv", "name,subject,grade\nIvan,Math,85\nOleg,Math,abc\n"))
    end
    assert_match(/рядок 3/, error.message)
  end

  def test_wrong_headers_malformed_and_extra_columns
    assert_raises(Grades::DataError) { Grades::CsvStore.load(write("h.csv", "a,b,c\n1,2,3\n")) }
    assert_raises(Grades::DataError) { Grades::CsvStore.load(write("m.csv", "name,subject,grade\nIvan,\"Math,85\n")) }
    assert_raises(Grades::DataError) { Grades::CsvStore.load(write("x.csv", "name,subject,grade\nIvan,Math,85,1\n")) }
  end

  def test_directory_raises_read_error
    assert_raises(Grades::ReadError) { Grades::CsvStore.load(@dir) }
  end

  def test_save_and_load_roundtrip
    path = File.join(@dir, "out.csv")
    journal = @journal.add(Grades::Record.parse(name: "Anna, Jr.", subject: "Math", grade: 88))
    Grades::CsvStore.save(journal, path)
    loaded, = Grades::CsvStore.load(path)

    assert_equal journal.records, loaded.records
    refute File.exist?("#{path}.tmp")
  end

  def test_save_failure_raises_write_error
    assert_raises(Grades::WriteError) { Grades::CsvStore.save(@journal, File.join(@dir, "no/such/dir.csv")) }
  end

  # --- Report ---

  def test_report_contains_all_sections
    text = Grades::Report.render(@journal, generated_at: Time.new(2026, 12, 16, 12, 0))

    assert_includes text, "Сформовано: 2026-12-16 12:00"
    assert_includes text, "Записів: 6, студентів: 3, предметів: 2"
    assert_match(/Найвищий середній бал: Maria \(93\.50\)/, text)
    assert_match(/Найнижчий середній бал: Oleg \(67\.50\)/, text)
    assert_match(/Math\s+80\.67/, text)
  end

  def test_report_saved_to_file
    path = Grades::Report.save(@journal, File.join(@dir, "report.txt"))

    assert_match(/СТАТИСТИЧНИЙ ЗВІТ/, File.read(path))
  end

  # --- Menu ---

  def run_menu(keys, journal: @journal, csv_path: File.join(@dir, "menu.csv"))
    output = StringIO.new
    menu = Grades::Menu.new(journal: journal, csv_path: csv_path, report_path: File.join(@dir, "report.txt"),
                            input: StringIO.new(keys.join("\n") + "\n"), output: output)
    menu.run
    [menu, output.string]
  end

  def test_menu_add_edit_delete_persist_to_csv
    path = File.join(@dir, "menu.csv")
    menu, out = run_menu(%w[7 Anna Math 88 8 2 91 9 1 y 0], csv_path: path)

    assert_match(/Оцінку додано/, out)
    assert_match(/Оцінку змінено/, out)
    assert_match(/Оцінку видалено/, out)
    saved, = Grades::CsvStore.load(path)
    assert_equal menu.journal.records, saved.records
    assert_equal 91, saved.find { |record| record.name == "Ivan" && record.subject == "Math" }.grade
    refute(saved.any? { |record| record.name == "Anna" })
  end

  def test_menu_bad_input_returns_to_menu
    _menu, out = run_menu(%w[x 7 Anna Math 150 8 99 0])

    assert_match(/Невідома команда «x»/, out)
    assert_match(/від 0 до 100, отримано 150/, out)
    assert_match(/Немає запису з номером 99/, out)
    assert_match(/До побачення!/, out)
  end

  def test_menu_delete_can_be_cancelled
    menu, out = run_menu(%w[9 1 n 0])

    assert_match(/Видалення скасовано/, out)
    assert_equal 6, menu.journal.size
  end

  def test_menu_keeps_old_state_when_save_fails
    menu, out = run_menu(%w[7 Anna Math 88 0], csv_path: File.join(@dir, "no/such/dir.csv"))

    assert_match(/Помилка: не вдалося зберегти/, out)
    assert_equal 6, menu.journal.size
  end

  def test_menu_stops_on_end_of_input
    _menu, out = run_menu([])

    assert_match(/До побачення!/, out)
  end
end
