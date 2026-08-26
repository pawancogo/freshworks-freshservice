# frozen_string_literal: true
module Itil
  class ItTaskAdditionalData < ApplicationRecord
    include Itil::ItTasksServiceItemsHelper

    belongs_to_account

    self.table_name = 'itil_task_additional_data'
    self.primary_key = :id
    belongs_to :task, class_name: 'Itil::ItTask', inverse_of: :itil_task_additional_data

    attribute :formulas, :json, default: {}

    # When the column is nil, returns {} (empty JSON object). Prefer +additional_data=+ for updates;
    # mutating the returned {} when the stored value is nil does not persist.
    def additional_data
      read_attribute(:additional_data) || {}
    end

    def service_items_response_hash(response_view)
      return if additional_data.blank?
      return additional_data if response_view == :not_expanded

      additional_data['service_items'].each do |field_key, field_hashes|
        idx = 0
        field_hashes.each do |field_hash|
          item = Catalog::Item.find_by(display_id: field_hash['item_id'])
          next unless item

          build_custom_fields_data(item.fields, field_key, field_hash['custom_fields'], response_view, idx)
          idx += 1
        end
      end

      additional_data
    end

    def activity_display_id
      additional_data.dig('activity_display_id')
    end
  end
end
