# frozen_string_literal: true

require "minitest/autorun"
require_relative "../09_orders"

class TestOrders < Minitest::Test
  def setup
    @orders = Orders::SAMPLE
  end

  def test_filter_orders_uses_block_condition
    paid = Orders.filter_orders(@orders) { |order| order[:status] == :paid }

    assert_equal [1, 3, 5], paid.map { |order| order[:id] }
  end

  def test_filter_orders_requires_block
    assert_raises(ArgumentError) { Orders.filter_orders(@orders) }
  end

  def test_discount_rules_are_lambdas
    [Orders::OVER_1000, Orders::BOOKS, Orders::ELECTRONICS].each { |rule| assert rule.lambda? }
  end

  def test_over_1000_rule
    big = Orders.build(id: 10, customer: "A", amount: 2000, status: :paid, category: :clothing)
    exactly = Orders.build(id: 11, customer: "B", amount: 1000, status: :paid, category: :clothing)

    assert_in_delta 1800.0, Orders.apply_discount(big, Orders::OVER_1000)[:amount]
    assert_in_delta 1000.0, Orders.apply_discount(exactly, Orders::OVER_1000)[:amount], 0.001, "рівно 1000 — не «понад»"
  end

  def test_category_rules
    book = Orders.build(id: 12, customer: "C", amount: 200, status: :paid, category: :books)
    gadget = Orders.build(id: 13, customer: "D", amount: 200, status: :paid, category: :electronics)

    assert_in_delta 190.0, Orders.apply_discount(book, Orders::BOOKS)[:amount]
    assert_in_delta 170.0, Orders.apply_discount(gadget, Orders::ELECTRONICS)[:amount]
    assert_in_delta 200.0, Orders.apply_discount(book, Orders::ELECTRONICS)[:amount]
  end

  def test_apply_discount_returns_copy_and_keeps_original
    original = @orders.first
    updated = Orders.apply_discount(original, Orders::ELECTRONICS)

    refute_same original, updated
    assert_equal 1250, original[:amount]
    assert_in_delta 1062.5, updated[:amount]
    assert_equal 15, updated[:discount_percent]
    assert_predicate original, :frozen?
  end

  def test_apply_discount_rejects_non_lambda
    plain_proc = Proc.new { |_order| 50 }

    assert_raises(ArgumentError) { Orders.apply_discount(@orders.first, plain_proc) }
  end

  def test_discount_rule_is_closure
    vip = Orders.discount_rule(20) { |order| order[:customer] == "Марко" }

    assert_equal 20, vip.call(@orders[2])
    assert_equal 0, vip.call(@orders[0])
  end

  def test_best_discount_picks_lowest_price
    best = Orders.best_discount(@orders.first)

    assert_equal 15, best[:discount_percent]
  end

  def test_process_orders_with_proc
    ids = Orders.process_orders(@orders, Proc.new { |order| order[:id] })

    assert_equal [1, 2, 3, 4, 5, 6], ids
    assert_match(/#1 Олена/, Orders.process_orders(@orders, Orders::DESCRIBE).first)
  end

  def test_process_orders_requires_proc
    assert_raises(ArgumentError) { Orders.process_orders(@orders, :to_s) }
  end

  def test_statistics
    stats = Orders.statistics(@orders)

    assert_equal 6, stats[:total_orders]
    assert_equal 3, stats[:paid_orders]
    assert_equal 4110, stats[:paid_total]
    assert_in_delta 1370.0, stats[:paid_average]
  end

  def test_statistics_empty
    assert_equal({ total_orders: 0, paid_orders: 0, paid_total: 0, paid_average: 0 }, Orders.statistics([]))
  end

  def test_source_data_is_not_mutated
    snapshot = Marshal.load(Marshal.dump(@orders))
    Orders.filter_orders(@orders) { |order| order[:amount] > 500 }
    @orders.each { |order| Orders.apply_discount(order, Orders::OVER_1000) }
    Orders.process_orders(@orders, Orders::DESCRIBE)
    Orders.statistics(@orders)

    assert_equal snapshot, @orders
  end

  def test_build_validates_fields
    assert_raises(ArgumentError) { Orders.build(id: 0, customer: "X", amount: 1, status: :paid, category: :books) }
    assert_raises(ArgumentError) { Orders.build(id: 1, customer: "X", amount: 1, status: :lost, category: :books) }
    assert_raises(ArgumentError) { Orders.build(id: 1, customer: "X", amount: 1, status: :paid, category: :toys) }
    assert_raises(ArgumentError) { Orders.build(id: 1, customer: " ", amount: 1, status: :paid, category: :books) }
    assert_raises(ArgumentError) { Orders.build(id: 1, customer: "X", amount: -5, status: :paid, category: :books) }
  end
end
