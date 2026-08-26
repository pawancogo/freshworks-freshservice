# frozen_string_literal: true

module Change
  module ChangeWindows
    # Service to fetch impacted services for a change window
    class ImpactedServicesFetcher < ApplicationService
      def initialize(change_window:)
        @change_window = change_window
      end

      def call
        return unless change_window

        associated_change_ids = change_window.itil_changes.ids
        config_item_ids = current_account.cmdb_impacted_service_requests.where(requestable_id: associated_change_ids, requestable_type: 'Itil::Change').pluck(:item_id)
        config_item_ids.uniq!
        current_account.config_items.services.preload(:cmdb_ci_level_0_field).where(id: config_item_ids)
      end

      private

      attr_reader :change_window
    end
  end
end
