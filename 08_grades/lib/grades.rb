# frozen_string_literal: true

# Лабораторна робота (16.11): аналіз успішності студентів.
# Студент: Павло Гаврась, КС-31. Викладач: Богдан Паршенцев.
#
# lib/ — код без побічних ефектів (лише повертає дані або піднімає виняток),
# bin/grades.rb — точка запуску: меню, друк, коди завершення.
require_relative "grades/errors"
require_relative "grades/record"
require_relative "grades/journal"
require_relative "grades/csv_store"
require_relative "grades/report"
require_relative "grades/menu"
