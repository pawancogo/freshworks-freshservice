# frozen_string_literal: true

require "solution/engine"

module Solution
  def self.current_locale
    User.current&.language || Account.current&.language || I18n.default_locale
  end
end
