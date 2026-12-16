# frozen_string_literal: true

# Завдання 7. ExpenseTracker — облік витрат з імпортом JSON і статистикою.
# Студент: Павло Гаврась, КС-31. Викладач: Богдан Паршенцев.
#
# lib/ — код без побічних ефектів, bin/expense_tracker.rb — точка запуску.
require_relative "expense_tracker/errors"
require_relative "expense_tracker/money"
require_relative "expense_tracker/expense"
require_relative "expense_tracker/ledger"
require_relative "expense_tracker/json_store"
require_relative "expense_tracker/report"
require_relative "expense_tracker/menu"
