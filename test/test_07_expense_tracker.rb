# frozen_string_literal: true

require "minitest/autorun"
require "stringio"
require "tmpdir"
require_relative "../07_expense_tracker/lib/expense_tracker"

class TestExpenseTracker < Minitest::Test
  ET = ExpenseTracker
  SAMPLE = File.expand_path("../07_expense_tracker/data/expenses.json", __dir__)
  IMPORT = File.expand_path("../07_expense_tracker/data/import_sample.json", __dir__)

  def setup
    @dir = Dir.mktmpdir
    @ledger, = ET::JsonStore.load(SAMPLE)
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def write(name, text)
    File.join(@dir, name).tap { |path| File.write(path, text) }
  end

  def item(**overrides)
    { "id" => 1, "date" => "2026-01-01", "amount_in_kopecks" => 100, "category" => "food", "description" => "a" }
      .merge(overrides.transform_keys(&:to_s))
  end

  # --- Expense: валідація полів ---

  def test_money_format
    assert_equal "125.50 грн", ET::Money.format(12_550)
    assert_equal "0.05 грн", ET::Money.format(5)
    assert_equal "0.00 грн", ET::Money.format(0)
  end

  def test_real_calendar_date
    assert_equal Date.new(2024, 2, 29), ET::Expense.parse_date("2024-02-29")
    %w[2026-02-29 2026-13-01 2026-1-5 05.12.2026 abc].each do |bad|
      assert_raises(ET::InputError, bad) { ET::Expense.parse_date(bad) }
    end
  end

  def test_amount_positive_integer_kopecks
    assert_equal 12_550, ET::Expense.parse_amount("12550")
    ["0", "-1", "12.5", "abc", ""].each { |bad| assert_raises(ET::InputError, bad) { ET::Expense.parse_amount(bad) } }
    assert_raises(ET::InputError) { ET::Expense.parse_amount("5", strict: true) }
  end

  def test_category_and_description
    assert_equal "food", ET::Expense.parse_category(" FOOD ")
    assert_raises(ET::InputError) { ET::Expense.parse_category("sport") }
    assert_equal "Обід", ET::Expense.parse_description("  Обід  ")
    assert_raises(ET::InputError) { ET::Expense.parse_description("   ") }
    assert_equal 200, ET::Expense.parse_description("я" * 200).length
    assert_raises(ET::InputError) { ET::Expense.parse_description("я" * 201) }
  end

  # --- Ledger ---

  def test_sorted_by_date_then_id
    assert_equal [1, 2, 3, 4, 5], @ledger.map(&:id)
    ledger = ET::Ledger.new([ET::Expense.build(**item(id: 2).transform_keys(&:to_sym)),
                             ET::Expense.build(**item(id: 1, date: "2026-01-01").transform_keys(&:to_sym))])
    assert_equal [1, 2], ledger.map(&:id)
  end

  def test_add_generates_next_id_and_is_immutable
    new_ledger, expense = @ledger.add(date: "2026-12-10", amount_in_kopecks: "4999", category: "food", description: "Обід")

    assert_equal 6, expense.id
    assert_equal 6, new_ledger.size
    assert_equal 5, @ledger.size
    assert_predicate @ledger, :frozen?
  end

  def test_import_renumbers_without_conflicts
    imported = ET::JsonStore.load_import(IMPORT)
    merged = @ledger.import(imported)

    assert_equal [6, 7], merged.map(&:id).last(2).sort
    assert_equal merged.map(&:id).uniq, merged.map(&:id)
    assert_equal 8, merged.next_id
  end

  def test_duplicate_ids_rejected
    expense = ET::Expense.build(**item.transform_keys(&:to_sym))

    assert_raises(ET::DataError) { ET::Ledger.new([expense, expense]) }
  end

  def test_filter_by_category_and_period
    assert_equal [1, 5], @ledger.filter(category: "food").map(&:id)
    assert_equal [2, 3, 4], @ledger.filter(from: Date.new(2026, 11, 3), to: Date.new(2026, 11, 30)).map(&:id)
    assert_equal [5], @ledger.filter(category: "food", from: Date.new(2026, 12, 1)).map(&:id)
    assert_empty @ledger.filter(category: "other")
    assert_raises(ET::InputError) { @ledger.filter(from: Date.new(2026, 12, 2), to: Date.new(2026, 12, 1)) }
  end

  def test_statistics
    stats = @ledger.statistics

    assert_equal 93_340, stats[:total]
    assert_equal 18_668, stats[:average]
    assert_equal 22_540, stats[:by_category]["food"]
    assert_equal 0, stats[:by_category]["other"]
    assert_equal 3, stats[:largest].id
    assert_equal({ "2026-11" => 83_350, "2026-12" => 9990 }, stats[:by_month])
  end

  def test_empty_results_show_zero_sum
    assert_match(/Витрат не знайдено\.\nСума: 0\.00 грн/, ET::Report.table([]))
    assert_match(/Загальна сума: 0\.00 грн/, ET::Report.statistics(ET::Ledger.new))
  end

  # --- JsonStore: поведінка з файлами ---

  def test_missing_file_starts_empty
    ledger, notice = ET::JsonStore.load(File.join(@dir, "none.json"))

    assert_empty ledger
    assert_match(/не знайдено/, notice)
  end

  def test_empty_array_is_valid
    ledger, notice = ET::JsonStore.load(write("e.json", "[]"))

    assert_empty ledger
    assert_nil notice
  end

  def test_bad_files_raise_data_error_and_stay_untouched
    ["", "  ", "{", '{"a":1}', "[1]",
     JSON.generate([item(id: "1")]), JSON.generate([item(amount_in_kopecks: 0)]),
     JSON.generate([item(amount_in_kopecks: "5")]), JSON.generate([item(date: "2026-02-30")]),
     JSON.generate([item(category: "sport")]), JSON.generate([item.except("description")]),
     JSON.generate([item, item(date: "2026-01-02")])].each_with_index do |content, index|
      path = write("bad#{index}.json", content)
      assert_raises(ET::DataError, content) { ET::JsonStore.load(path) }
      assert_equal content, File.read(path)
    end
  end

  def test_read_error_for_directory
    assert_raises(ET::ReadError) { ET::JsonStore.load(@dir) }
  end

  def test_save_roundtrip_and_failure
    path = File.join(@dir, "out.json")
    ET::JsonStore.save(@ledger, path)
    loaded, = ET::JsonStore.load(path)

    assert_equal @ledger.expenses, loaded.expenses
    assert_raises(ET::WriteError) { ET::JsonStore.save(@ledger, File.join(@dir, "no/dir.json")) }
  end

  # --- Menu ---

  def run_menu(keys, data_path: File.join(@dir, "menu.json"))
    output = StringIO.new
    menu = ET::Menu.new(ledger: @ledger, data_path: data_path,
                        input: StringIO.new(keys.join("\n") + "\n"), output: output)
    menu.run
    [menu, output.string]
  end

  def test_menu_add_delete_import_persist
    path = File.join(@dir, "menu.json")
    menu, out = run_menu(["1", "2026-12-10", "-5", "4999", "food", "", "Обід", "4", "2", "y", "6", IMPORT, "0"],
                         data_path: path)

    assert_match(/Додано витрату #6 на 49\.99 грн/, out)
    assert_match(/Сума має бути додатною/, out)
    assert_match(/Опис не може бути порожнім/, out)
    assert_match(/Витрату #2 видалено/, out)
    assert_match(/Імпортовано записів: 2 \(нові id 7–8\)/, out)
    saved, = ET::JsonStore.load(path)
    assert_equal menu.ledger.expenses, saved.expenses
    refute saved.find(2)
  end

  def test_menu_wrong_command_and_cancel
    menu, out = run_menu(%w[x 4 1 n 0])

    assert_match(/Невідома команда «x»/, out)
    assert_match(/Видалення скасовано/, out)
    assert_equal 5, menu.ledger.size
  end

  def test_menu_bad_import_keeps_records
    bad = write("bad.json", JSON.generate([item(date: "2026-13-01")]))
    menu, out = run_menu(["6", bad, "0"])

    assert_match(/запис №1: Такої дати не існує/, out)
    assert_equal 5, menu.ledger.size
  end

  def test_menu_rolls_back_when_save_fails
    menu, out = run_menu(["1", "", "100", "food", "Хліб", "0"], data_path: File.join(@dir, "no/dir.json"))

    assert_match(/Зміни НЕ збережено, попередній стан відновлено/, out)
    assert_equal 5, menu.ledger.size
  end

  def test_menu_period_validation
    _menu, out = run_menu(["3", "", "2026-12-10", "2026-12-01", "0"])

    assert_match(/Початкова дата 2026-12-10 пізніша за кінцеву 2026-12-01/, out)
  end

  def test_menu_end_of_input
    _menu, out = run_menu(["1", "2026-12-10"])

    assert_match(/Роботу завершено/, out)
  end
end
