# frozen_string_literal: true

module ServiceBot
  module ExperienceHandler
    module Gchat
      module ResponseWrapper
        CARD_UPDATE_TYPES = %w[UPDATE_MESSAGE NEW_MESSAGE UPDATE_USER_MESSAGE_CARDS].freeze

        module_function

        def wrap(data)
          return { view: data } unless data.is_a?(Hash)

          symbolized = JSON.parse(data.to_json, symbolize_names: true)
          return { view: data } unless CARD_UPDATE_TYPES.include?(symbolized.dig(:actionResponse, :type).to_s)

          { type: 'VIEW_UPDATE', view: symbolized.except(:actionResponse) }
        end
      end
    end
  end
end
