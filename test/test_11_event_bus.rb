# frozen_string_literal: true

require "minitest/autorun"
require_relative "../11_event_bus"

class TestEventBus < Minitest::Test
  def setup
    @bus = EventBus.new
    @calls = []
  end

  def test_subscribe_returns_unique_ids
    first = @bus.subscribe(:a) { nil }
    second = @bus.subscribe(:b) { nil }
    third = @bus.subscribe(:a) { nil }

    assert_equal 3, [first, second, third].uniq.size
  end

  def test_subscribe_requires_block
    assert_raises(ArgumentError) { @bus.subscribe(:a) }
  end

  def test_publish_calls_handlers_in_registration_order
    @bus.subscribe(:order) { |payload| @calls << [:first, payload] }
    @bus.subscribe(:order) { |payload| @calls << [:second, payload] }
    @bus.subscribe(:other) { |_payload| @calls << :never }

    record = @bus.publish(:order, 42)

    assert_equal [[:first, 42], [:second, 42]], @calls
    assert_equal :delivered, record.status
    assert_equal 2, record.handled
  end

  def test_string_and_symbol_event_names_are_the_same
    @bus.subscribe("order") { |_payload| @calls << :ok }
    @bus.publish(:order)

    assert_equal [:ok], @calls
  end

  def test_unsubscribe
    id = @bus.subscribe(:order) { |_payload| @calls << :removed }
    @bus.subscribe(:order) { |_payload| @calls << :kept }

    assert @bus.unsubscribe(:order, id)
    refute @bus.unsubscribe(:order, id)
    @bus.publish(:order)
    assert_equal [:kept], @calls
  end

  def test_middleware_order_and_payload_change
    @bus.use(->(payload, next_handler) { next_handler.call(payload + [:first]) })
    @bus.use(Proc.new { |payload, next_handler| next_handler.call(payload + [:second]) })
    @bus.subscribe(:e) { |payload| @calls << payload }

    @bus.publish(:e, [])

    assert_equal [%i[first second]], @calls
  end

  def test_middleware_can_stop_processing
    @bus.use(->(_payload, _next_handler) { nil })
    @bus.subscribe(:e) { |_payload| @calls << :never }

    record = @bus.publish(:e, 1)

    assert_empty @calls
    assert_predicate record, :rejected?
  end

  def test_use_rejects_non_callable
    assert_raises(ArgumentError) { @bus.use(:not_a_proc) }
  end

  def test_filters_reject_event_if_any_returns_false
    @bus.add_filter(:e, ->(payload) { payload.positive? })
    @bus.add_filter(:e, ->(payload) { payload < 100 })
    @bus.subscribe(:e) { |payload| @calls << payload }

    [5, -1, 500, 7].each { |value| @bus.publish(:e, value) }

    assert_equal [5, 7], @calls
  end

  def test_filter_must_be_lambda
    assert_raises(ArgumentError) { @bus.add_filter(:e, Proc.new { true }) }
  end

  def test_error_in_one_subscriber_does_not_stop_others
    errors = []
    @bus.on_error { |event, error, id| errors << [event, error.message, id] }
    @bus.subscribe(:e) { |_payload| @calls << :before }
    bad_id = @bus.subscribe(:e) { |_payload| raise "boom" }
    @bus.subscribe(:e) { |_payload| @calls << :after }

    record = @bus.publish(:e)

    assert_equal %i[before after], @calls
    assert_equal [[:e, "boom", bad_id]], errors
    assert_equal 2, record.handled
    assert_equal 1, record.errors
  end

  def test_error_without_on_error_goes_to_stderr
    @bus.subscribe(:e) { |_payload| raise ArgumentError, "bad" }

    _out, err = capture_io { @bus.publish(:e) }

    assert_match(/ArgumentError: bad/, err)
  end

  def test_rate_limiter_is_closure_with_own_counter
    limiter_a = EventBus.create_rate_limiter(2)
    limiter_b = EventBus.create_rate_limiter(1)

    assert_equal [true, true, false, false], Array.new(4) { limiter_a.call(nil) }
    assert_equal [true, false], Array.new(2) { limiter_b.call(nil) }
    assert_predicate limiter_a, :lambda?
  end

  def test_rate_limiter_as_global_filter
    @bus.add_filter(EventBus::ANY_EVENT, EventBus.create_rate_limiter(3))
    @bus.subscribe(:a) { |_payload| @calls << :a }
    @bus.subscribe(:b) { |_payload| @calls << :b }

    %i[a b a b a].each { |event| @bus.publish(event) }

    assert_equal %i[a b a], @calls
  end

  def test_stats
    @bus.add_filter(:e, ->(payload) { payload != :skip })
    @bus.on_error { |*| nil }
    @bus.subscribe(:e) { |_payload| nil }
    @bus.subscribe(:e) { |payload| raise "x" if payload == :fail }

    %i[ok fail skip ok].each { |payload| @bus.publish(:e, payload) }
    @bus.publish(:other)

    assert_equal({ published: 5, handled: 5, errors: 1, rejected: 1, by_event: { e: 4, other: 1 } }, @bus.stats)
  end

  def test_event_log_is_enumerable
    assert_includes EventBus::EventLog.ancestors, Enumerable
  end

  def test_invalid_event_name
    assert_raises(ArgumentError) { @bus.publish(123) }
  end
end
