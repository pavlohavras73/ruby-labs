# frozen_string_literal: true

# Завдання 9. Система обробки замовлень інтернет-магазину
# Студент: Павло Гаврась, КС-31
# Викладач: Богдан Паршенцев
#
# Що показує завдання:
# - Block  — умова фільтрації в filter_orders { |order| ... };
# - Lambda — правила знижок (строга перевірка кількості аргументів, return як у методі);
# - Proc   — операція для кожного замовлення в process_orders;
# - Closure — фабрика discount_rule «запам'ятовує» відсоток і умову;
# - map / select / reduce — у статистиці.
#
# Початкові дані не змінюються: замовлення заморожені (freeze),
# а apply_discount повертає НОВУ копію замовлення.
module Orders
  STATUSES = %i[paid pending cancelled].freeze
  CATEGORIES = %i[books electronics clothing].freeze

  module_function

  # Створює перевірене і заморожене замовлення.
  def build(id:, customer:, amount:, status:, category:)
    raise ArgumentError, "id має бути додатним цілим числом" unless id.is_a?(Integer) && id.positive?
    raise ArgumentError, "customer не може бути порожнім" if customer.to_s.strip.empty?
    raise ArgumentError, "amount має бути невід'ємним числом" unless amount.is_a?(Numeric) && !amount.negative?
    raise ArgumentError, "Невідомий статус: #{status.inspect}" unless STATUSES.include?(status)
    raise ArgumentError, "Невідома категорія: #{category.inspect}" unless CATEGORIES.include?(category)

    { id: id, customer: customer.strip.freeze, amount: amount, status: status, category: category }.freeze
  end

  # 1. Фільтрація: умову передають блоком, результат — новий масив.
  def filter_orders(orders, &condition)
    raise ArgumentError, "filter_orders потребує блок з умовою" unless condition

    orders.select(&condition)
  end

  # Фабрика правил знижки (замикання): повертає Lambda, яка «пам'ятає»
  # percent і condition. Lambda повертає відсоток знижки для замовлення (0 — не підходить).
  def discount_rule(percent, &condition)
    raise ArgumentError, "Відсоток знижки має бути в межах 0..100" unless percent.is_a?(Numeric) && percent.between?(0, 100)
    raise ArgumentError, "discount_rule потребує блок з умовою" unless condition

    ->(order) { condition.call(order) ? percent : 0 }
  end

  # 2. Три правила знижок (Lambda).
  OVER_1000 = discount_rule(10) { |order| order[:amount] > 1000 }
  BOOKS = discount_rule(5) { |order| order[:category] == :books }
  ELECTRONICS = discount_rule(15) { |order| order[:category] == :electronics }
  DISCOUNT_RULES = { "10% понад 1000" => OVER_1000, "5% books" => BOOKS, "15% electronics" => ELECTRONICS }.freeze

  # Застосовує передану лямбду і повертає ОНОВЛЕНУ КОПІЮ замовлення.
  # Оригінал не змінюється (він заморожений).
  def apply_discount(order, rule)
    raise ArgumentError, "rule має бути Lambda" unless rule.is_a?(Proc) && rule.lambda?

    percent = rule.call(order)
    discounted = (order[:amount] * (100 - percent) / 100.0).round(2)
    order.merge(amount: discounted, discount_percent: percent).freeze
  end

  # Найвигідніша для покупця знижка серед кількох правил (знижки не сумуються).
  def best_discount(order, rules = DISCOUNT_RULES.values)
    rules.map { |rule| apply_discount(order, rule) }.min_by { |candidate| candidate[:amount] }
  end

  # 3. Обробка: операцію передають як Proc, результат кожного виклику збирається в масив.
  def process_orders(orders, operation)
    raise ArgumentError, "operation має бути Proc" unless operation.is_a?(Proc)

    orders.map { |order| operation.call(order) }
  end

  # 4. Статистика: map / select / reduce.
  def statistics(orders)
    paid_amounts = orders.select { |order| order[:status] == :paid }.map { |order| order[:amount] }
    paid_total = paid_amounts.reduce(0) { |sum, amount| sum + amount }
    average = paid_amounts.empty? ? 0 : (paid_total.to_f / paid_amounts.size).round(2)

    { total_orders: orders.size, paid_orders: paid_amounts.size, paid_total: paid_total, paid_average: average }
  end

  # Операції для process_orders — саме Proc (Proc.new), а не Lambda.
  DESCRIBE = Proc.new do |order|
    format("#%<id>d %<customer>-8s %<category>-11s %<status>-9s %<amount>10.2f грн",
           id: order[:id], customer: order[:customer], category: order[:category],
           status: order[:status], amount: order[:amount])
  end

  SAMPLE = [
    build(id: 1, customer: "Олена", amount: 1250, status: :paid, category: :electronics),
    build(id: 2, customer: "Іван", amount: 320, status: :pending, category: :books),
    build(id: 3, customer: "Марко", amount: 2100, status: :paid, category: :clothing),
    build(id: 4, customer: "Софія", amount: 480, status: :cancelled, category: :books),
    build(id: 5, customer: "Тарас", amount: 760, status: :paid, category: :books),
    build(id: 6, customer: "Ірина", amount: 5400, status: :pending, category: :electronics)
  ].freeze
end

if __FILE__ == $PROGRAM_NAME
  orders = Orders::SAMPLE

  puts "=== Усі замовлення (process_orders + Proc) ==="
  puts Orders.process_orders(orders, Orders::DESCRIBE)

  puts "\n=== Оплачені замовлення понад 1000 грн (filter_orders + блок) ==="
  expensive_paid = Orders.filter_orders(orders) { |order| order[:status] == :paid && order[:amount] > 1000 }
  puts Orders.process_orders(expensive_paid, Orders::DESCRIBE)

  puts "\n=== Знижки (apply_discount + Lambda) ==="
  Orders::DISCOUNT_RULES.each do |name, rule|
    puts "#{name}:"
    orders.each do |order|
      updated = Orders.apply_discount(order, rule)
      next if updated[:discount_percent].zero?

      puts format("  #%<id>d %<old>.2f -> %<new>.2f грн", id: order[:id], old: order[:amount], new: updated[:amount])
    end
  end

  puts "\n=== Найвигідніша знижка для кожного замовлення ==="
  orders.each do |order|
    best = Orders.best_discount(order)
    puts format("  #%<id>d -%<pct>d%% -> %<sum>.2f грн", id: order[:id], pct: best[:discount_percent], sum: best[:amount])
  end

  puts "\n=== Статистика (map / select / reduce) ==="
  stats = Orders.statistics(orders)
  puts "Усього замовлень: #{stats[:total_orders]}"
  puts "Оплачених: #{stats[:paid_orders]}"
  puts format("Сума оплачених: %.2f грн", stats[:paid_total])
  puts format("Середня вартість оплаченого: %.2f грн", stats[:paid_average])
end
