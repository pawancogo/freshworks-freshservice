# frozen_string_literal: true

module ServiceBot
  class ViewHelper
    def self.random_description(key, params)
      selected_key = I18n.t(key).keys.sample
      I18n.t("#{key}.#{selected_key}", **params)
    end
  end
end
