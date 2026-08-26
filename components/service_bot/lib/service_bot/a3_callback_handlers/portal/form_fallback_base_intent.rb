# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Portal
      class FormFallbackBaseIntent < BaseIntent
        private

        def service_item_data
          @_service_item_data ||= message.dig(:service_item_data).with_indifferent_access
        end

        def catalog_id
          service_item_data[:catalog_id]
        end

        def item
          return nil if catalog_id.blank?
          @_item ||= Account.current.catalog_items.find_by(id: catalog_id)
        end
      end
    end
  end
end
