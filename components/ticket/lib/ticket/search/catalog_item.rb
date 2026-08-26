# frozen_string_literal: true
module Ticket
  module Search
    module CatalogItem
      class << self
        def update_association?(item)
          item.model_changes&.key?(:category_id)
        end

        def fetch_custom_write_params(item)
          { conditions: { tickets: { service_item: "catalog_requested_items.item_id = #{item.id}" }}, value: item.id }
        end
      end
    end
  end
end
