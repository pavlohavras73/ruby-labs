# frozen_string_literal: true

module ExpenseTracker
  # Гроші зберігаються цілими копійками (без Float), а показуються гривнями.
  module Money
    module_function

    # 12550 -> "125.50 грн"
    def format(kopecks)
      Kernel.format("%<uah>d.%<kop>02d грн", uah: kopecks / 100, kop: kopecks % 100)
    end
  end
end
