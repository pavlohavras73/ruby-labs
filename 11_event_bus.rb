# frozen_string_literal: true

# Завдання 11. Система обробки подій (EventBus)
# Студент: Павло Гаврась, КС-31
# Викладач: Богдан Паршенцев
#
# - Block   — subscribe(event) { |payload| ... } та on_error { |event, error, id| ... };
# - Proc / Lambda — middleware (use), фільтри (add_filter);
# - Closure — create_rate_limiter(limit) з внутрішнім лічильником,
#             ланцюжок middleware (кожна ланка «пам'ятає» наступну);
# - Enumerable — журнал публікацій EventLog і підрахунок stats.
# Глобальних змінних немає: увесь стан живе в екземплярі EventBus.
class EventBus
  ANY_EVENT = :*

  Subscriber = Struct.new(:id, :handler)

  # Один запис журналу — результат однієї публікації.
  Record = Data.define(:event, :status, :handled, :errors) do
    def rejected? = status == :rejected
  end

  # Журнал публікацій. include Enumerable дає count, sum, group_by, … через each.
  class EventLog
    include Enumerable

    def initialize
      @records = []
    end

    def <<(record)
      @records << record
      self
    end

    def each(&)
      @records.each(&)
    end
  end

  # 5. Замикання: лічильник count живе всередині Lambda між викликами.
  def self.create_rate_limiter(limit)
    raise ArgumentError, "limit має бути невід'ємним цілим" unless limit.is_a?(Integer) && !limit.negative?

    count = 0
    lambda do |_payload|
      return false if count >= limit

      count += 1
      true
    end
  end

  def initialize
    @subscribers = {}
    @filters = {}
    @middlewares = []
    @error_handlers = []
    @log = EventLog.new
    @last_id = 0
  end

  # 1. Реєстрація обробника; повертає унікальний (у межах шини) ID.
  def subscribe(event, &handler)
    raise ArgumentError, "subscribe потребує блок-обробник" unless handler

    @last_id += 1
    list_for(@subscribers, event) << Subscriber.new(@last_id, handler)
    @last_id
  end

  # Повертає true, якщо обробник знайдено й видалено.
  def unsubscribe(event, id)
    subscribers = @subscribers.fetch(key(event), [])
    !subscribers.reject! { |subscriber| subscriber.id == id }.nil?
  end

  # 2. Middleware: Proc/Lambda виду ->(payload, next_handler) { ... }.
  # Щоб передати далі — викликати next_handler.call(payload); не викликати — зупинити обробку.
  def use(middleware)
    raise ArgumentError, "middleware має бути Proc або Lambda" unless middleware.is_a?(Proc)

    @middlewares << middleware
    self
  end

  # 3. Фільтр — Lambda(payload) -> true/false. EventBus::ANY_EVENT — фільтр для всіх подій.
  def add_filter(event, predicate)
    raise ArgumentError, "predicate має бути Lambda" unless predicate.is_a?(Proc) && predicate.lambda?

    list_for(@filters, event) << predicate
    self
  end

  # 4. Обробник помилок підписників: { |event, error, subscriber_id| ... }.
  def on_error(&handler)
    raise ArgumentError, "on_error потребує блок" unless handler

    @error_handlers << handler
    self
  end

  # Публікує подію. Повертає Record з результатом (його ж додає в журнал).
  def publish(event, payload = nil)
    event = key(event)
    record = filters_pass?(event, payload) ? run_pipeline(event, payload) : rejected(event)
    @log << record
    record
  end

  # 6. Статистика через методи Enumerable журналу.
  def stats
    {
      published: @log.count,
      handled: @log.sum(&:handled),
      errors: @log.sum(&:errors),
      rejected: @log.count(&:rejected?),
      by_event: @log.group_by(&:event).transform_values(&:size)
    }
  end

  private

  def key(event)
    raise ArgumentError, "Назва події має бути Symbol або String" unless event.is_a?(Symbol) || event.is_a?(String)

    event.to_sym
  end

  def list_for(hash, event)
    hash[key(event)] ||= []
  end

  def filters_pass?(event, payload)
    predicates = @filters.fetch(event, []) + @filters.fetch(ANY_EVENT, [])
    predicates.all? { |predicate| predicate.call(payload) }
  end

  # Збирає ланцюжок middleware у порядку реєстрації: перший use викликається першим.
  # Кожна ланка — замикання, яке «пам'ятає» наступну (next_handler).
  def run_pipeline(event, payload)
    result = nil
    deliver = ->(final_payload) { result = deliver(event, final_payload) }
    chain = @middlewares.reverse.reduce(deliver) do |next_handler, middleware|
      ->(current_payload) { middleware.call(current_payload, next_handler) }
    end
    chain.call(payload)
    result || rejected(event)
  end

  # Викликає підписників у порядку реєстрації; помилка одного не зупиняє інших.
  def deliver(event, payload)
    handled = 0
    errors = 0
    @subscribers.fetch(event, []).dup.each do |subscriber|
      subscriber.handler.call(payload)
      handled += 1
    rescue StandardError => e
      errors += 1
      report_error(event, e, subscriber.id)
    end
    Record.new(event: event, status: :delivered, handled: handled, errors: errors)
  end

  def report_error(event, error, subscriber_id)
    if @error_handlers.empty?
      warn "[EventBus] #{event}: #{error.class}: #{error.message} (підписник ##{subscriber_id})"
    else
      @error_handlers.each { |handler| handler.call(event, error, subscriber_id) }
    end
  end

  def rejected(event)
    Record.new(event: event, status: :rejected, handled: 0, errors: 0)
  end
end

if __FILE__ == $PROGRAM_NAME
  bus = EventBus.new

  # Middleware (Lambda): додає час; Proc: блокує тестові замовлення.
  bus.use(->(payload, next_handler) { next_handler.call(payload.merge(received_at: "12:00")) })
  bus.use(Proc.new do |payload, next_handler|
    if payload[:test]
      puts "  [middleware] тестове замовлення ##{payload[:id]} зупинено"
    else
      next_handler.call(payload)
    end
  end)

  bus.add_filter(:order_created, ->(payload) { payload[:amount].positive? })
  bus.add_filter(EventBus::ANY_EVENT, EventBus.create_rate_limiter(4))
  bus.on_error { |event, error, id| puts "  [on_error] #{event}: #{error.message} (підписник ##{id})" }

  mail_id = bus.subscribe(:order_created) { |order| puts "  Лист клієнту: замовлення ##{order[:id]} на #{order[:amount]} грн" }
  bus.subscribe(:order_created) { |order| raise "склад недоступний" if order[:amount] > 1000 }
  bus.subscribe(:order_created) { |order| puts "  Аналітика: ##{order[:id]} отримано о #{order[:received_at]}" }

  puts "=== Публікації ==="
  [
    { id: 1, amount: 500 },
    { id: 2, amount: 1500 },
    { id: 3, amount: 0 },
    { id: 4, amount: 300, test: true }
  ].each do |order|
    puts "order_created ##{order[:id]}:"
    puts "  -> #{bus.publish(:order_created, order).status}"
  end

  bus.unsubscribe(:order_created, mail_id)
  puts "order_created #5 (без листа):"
  bus.publish(:order_created, { id: 5, amount: 200 })
  puts "order_created #6 (понад ліміт: 4 публікації вже пройшли фільтри):"
  puts "  -> #{bus.publish(:order_created, { id: 6, amount: 200 }).status}"

  puts "\n=== Статистика ==="
  bus.stats.each { |name, value| puts "#{name}: #{value}" }
end
