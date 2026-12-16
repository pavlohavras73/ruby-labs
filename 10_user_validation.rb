# frozen_string_literal: true

# Завдання 10. Універсальна система перевірки даних користувачів
# Студент: Павло Гаврась, КС-31
# Викладач: Богдан Паршенцев
#
# Ідея: правило валідації — це Lambda, яка отримує значення і повертає
# текст помилки (String) або nil, якщо все гаразд. Тому правила легко
# комбінувати в масиви, а validate просто збирає всі помилки.
#
# - Lambda  — кожне правило (NAME, AGE, EMAIL, пароль…);
# - Closure — create_min_length_validator(length) і фабрика rule(message) { ... };
# - Block   — process_users(users) { |user| ... } та умова в rule;
# - Proc    — PRINT_REPORT, який передається в process_users як блок (&PRINT_REPORT).
module UserValidation
  EMAIL_FORMAT = /\A[^@\s]+@[^@\s]+\.[^@\s]+\z/

  module_function

  # Фабрика правил (замикання): повертає Lambda, яка «пам'ятає» message і check.
  def rule(message, &check)
    raise ArgumentError, "rule потребує блок з умовою" unless check

    ->(value) { check.call(value) ? nil : message }
  end

  # 3. Власне правило через замикання: length зберігається всередині Lambda.
  def create_min_length_validator(length)
    raise ArgumentError, "length має бути невід'ємним цілим" unless length.is_a?(Integer) && !length.negative?

    rule("Мінімальна довжина — #{length} символів") { |value| value.is_a?(String) && value.length >= length }
  end

  # 1. Набір правил (Lambda).
  NAME = rule("Ім'я повинно бути рядком від 3 до 30 символів") do |value|
    value.is_a?(String) && value.strip.length.between?(3, 30)
  end
  AGE = rule("Вік повинен бути від 18 до 100") { |value| value.is_a?(Integer) && value.between?(18, 100) }
  EMAIL = rule("Некоректний email") { |value| value.is_a?(String) && value.match?(EMAIL_FORMAT) }
  REQUIRED = rule("Поле обов'язкове") { |value| !value.nil? && !value.to_s.strip.empty? }

  # Пароль — це комбінація трьох правил: користувач одразу бачить усі проблеми.
  PASSWORD = [
    create_min_length_validator(8),
    rule("Пароль повинен містити хоча б одну цифру") { |value| value.to_s.match?(/\d/) },
    rule("Пароль повинен містити хоча б одну велику літеру") { |value| value.to_s.match?(/\p{Lu}/) }
  ].freeze

  # 2. Універсальний валідатор: перевіряє ВСІ правила (без зупинки на першій
  # помилці) і повертає масив повідомлень.
  def validate(value, rules)
    Array(rules).filter_map { |check| check.call(value) }
  end

  # 6. Умовна валідація: Lambda отримує всього користувача і повертає
  # правила для поля. Молодше 21 року — parent_email обов'язковий, а якщо
  # заповнений — має бути коректним email (без дубля «обов'язкове» + «некоректний»).
  PARENT_EMAIL = lambda do |user|
    age = user[:age]
    return [] unless age.is_a?(Integer) && age < 21

    REQUIRED.call(user[:parent_email]) ? [REQUIRED] : [EMAIL]
  end

  DEFAULT_VALIDATORS = {
    name: [NAME],
    age: [AGE],
    email: [EMAIL],
    password: PASSWORD,
    parent_email: PARENT_EMAIL
  }.freeze

  # 4. Перевіряє всі поля і повертає Hash { поле => [помилки] }.
  # Значення у validators — або масив правил, або Lambda(user) -> масив правил (умовна валідація).
  def validate_user(user, validators = DEFAULT_VALIDATORS)
    validators.to_h do |field, rules|
      field_rules = rules.respond_to?(:call) ? rules.call(user) : rules
      [field, validate(user[field], field_rules)]
    end
  end

  def valid?(errors)
    errors.values.all?(&:empty?)
  end

  # 5. Передає кожного користувача в блок. Без блоку — повертає Enumerator.
  def process_users(users)
    return enum_for(:process_users, users) unless block_given?

    users.each { |user| yield user }
    users
  end

  # Proc для виведення звіту (передається в process_users через &).
  PRINT_REPORT = Proc.new do |user|
    errors = validate_user(user)
    if valid?(errors)
      puts "✔ #{user[:name]}: помилок немає"
    else
      puts "✘ #{user[:name].inspect}:"
      errors.each { |field, messages| messages.each { |message| puts "    #{field}: #{message}" } }
    end
  end

  SAMPLE_USERS = [
    { name: "Олена", age: 25, email: "olena@example.com", password: "Secret123" },
    { name: "Ів", age: 17, email: "ivan.example.com", password: "short" },
    { name: "Марко", age: 19, email: "marko@example.com", password: "Passw0rdX", parent_email: "mom@example.com" },
    { name: "Софія", age: 20, email: "sofia@example.com", password: "qwertyuiop" },
    { name: "  ", age: "30", email: nil, password: "ALLCAPS12" }
  ].map(&:freeze).freeze
end

if __FILE__ == $PROGRAM_NAME
  puts "=== Перевірка користувачів (process_users + Proc як блок) ==="
  UserValidation.process_users(UserValidation::SAMPLE_USERS, &UserValidation::PRINT_REPORT)

  puts "\n=== Власне правило через замикання ==="
  min3 = UserValidation.create_min_length_validator(3)
  min10 = UserValidation.create_min_length_validator(10)
  puts "\"Ruby\" min3: #{UserValidation.validate('Ruby', [min3]).inspect}"
  puts "\"Ruby\" min10: #{UserValidation.validate('Ruby', [min10]).inspect}"

  puts "\n=== Hash помилок для одного користувача ==="
  p UserValidation.validate_user(UserValidation::SAMPLE_USERS[1])
end
