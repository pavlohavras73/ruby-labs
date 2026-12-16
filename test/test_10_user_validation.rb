# frozen_string_literal: true

require "minitest/autorun"
require_relative "../10_user_validation"

class TestUserValidation < Minitest::Test
  V = UserValidation

  def valid_user(**overrides)
    { name: "Олена", age: 25, email: "olena@example.com", password: "Secret123" }.merge(overrides)
  end

  def test_rules_are_lambdas
    ([V::NAME, V::AGE, V::EMAIL, V::REQUIRED, V::PARENT_EMAIL] + V::PASSWORD).each { |rule| assert rule.lambda? }
  end

  def test_name_rule
    assert_nil V::NAME.call("Іван")
    assert_nil V::NAME.call("abc")
    assert_nil V::NAME.call("a" * 30)
    refute_nil V::NAME.call("ab")
    refute_nil V::NAME.call("a" * 31)
    refute_nil V::NAME.call(42)
  end

  def test_age_rule
    assert_nil V::AGE.call(18)
    assert_nil V::AGE.call(100)
    assert_equal "Вік повинен бути від 18 до 100", V::AGE.call(17)
    refute_nil V::AGE.call(101)
    refute_nil V::AGE.call("30")
    refute_nil V::AGE.call(30.5)
  end

  def test_email_rule
    assert_nil V::EMAIL.call("a@b.co")
    assert_equal "Некоректний email", V::EMAIL.call("a.b.co")
    refute_nil V::EMAIL.call("a@b")
    refute_nil V::EMAIL.call("a b@c.d")
    refute_nil V::EMAIL.call(nil)
  end

  def test_password_reports_all_problems_at_once
    assert_empty V.validate("Secret123", V::PASSWORD)
    assert_equal 3, V.validate("abc", V::PASSWORD).size
    assert_equal ["Пароль повинен містити хоча б одну велику літеру"], V.validate("secret123", V::PASSWORD)
  end

  def test_validate_does_not_stop_after_first_error
    errors = V.validate("x", [V::NAME, V::EMAIL, V.create_min_length_validator(5)])

    assert_equal 3, errors.size
  end

  def test_min_length_validator_is_closure
    min3 = V.create_min_length_validator(3)
    min10 = V.create_min_length_validator(10)

    assert_nil min3.call("Ruby")
    assert_equal "Мінімальна довжина — 10 символів", min10.call("Ruby")
    assert_raises(ArgumentError) { V.create_min_length_validator(-1) }
  end

  def test_validate_user_returns_hash_for_every_field
    errors = V.validate_user(valid_user(age: 15, email: "bad"))

    assert_equal %i[name age email password parent_email], errors.keys
    assert_empty errors[:name]
    assert_equal ["Вік повинен бути від 18 до 100"], errors[:age]
    assert_equal ["Некоректний email"], errors[:email]
  end

  def test_valid_adult_has_no_errors
    assert V.valid?(V.validate_user(valid_user))
  end

  def test_conditional_parent_email_under_21
    assert_equal ["Поле обов'язкове"], V.validate_user(valid_user(age: 20))[:parent_email]
    assert_equal ["Некоректний email"], V.validate_user(valid_user(age: 20, parent_email: "mom"))[:parent_email]
    assert_empty V.validate_user(valid_user(age: 20, parent_email: "mom@example.com"))[:parent_email]
    assert_empty V.validate_user(valid_user(age: 21))[:parent_email]
  end

  def test_custom_validators_can_be_combined
    validators = { name: [V::NAME, V.create_min_length_validator(5)] }

    assert_equal({ name: ["Мінімальна довжина — 5 символів"] }, V.validate_user({ name: "Іван" }, validators))
  end

  def test_process_users_yields_each_user
    seen = []
    V.process_users(V::SAMPLE_USERS) { |user| seen << user[:name] }

    assert_equal V::SAMPLE_USERS.map { |user| user[:name] }, seen
    assert_kind_of Enumerator, V.process_users(V::SAMPLE_USERS)
  end

  def test_print_report_is_proc_usable_as_block
    refute V::PRINT_REPORT.lambda?
    out, = capture_io { V.process_users([valid_user], &V::PRINT_REPORT) }

    assert_match(/Олена: помилок немає/, out)
  end

  def test_source_data_is_not_mutated
    snapshot = Marshal.load(Marshal.dump(V::SAMPLE_USERS))
    capture_io { V.process_users(V::SAMPLE_USERS, &V::PRINT_REPORT) }

    assert_equal snapshot, V::SAMPLE_USERS
  end
end
