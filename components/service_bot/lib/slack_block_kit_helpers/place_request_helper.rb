# frozen_string_literal: true

module SlackBlockKitHelpers
  module PlaceRequestHelper
    def self.item_cost(item)
      "#{I18n.t('answer_bot.templates.cost_per_item')}: #{item[:currency_symbol]}#{item[:cost]}"
    end
  end
end
