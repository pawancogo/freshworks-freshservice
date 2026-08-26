# frozen_string_literal: true

module Cmdb
  module Requests
    module Analyzer
      class ImpactedServicesAssociationService < ApplicationService
        include ImpactedServicesAnalyzerHelper

        def initialize(requestable_id:, requestable_type:, item_id:, event_information:)
          @requestable = load_requestable(requestable_id, requestable_type)
          @item = load_item(item_id)
          @event_information = event_information
        end

        def call
          return if requestable.cmdb_impacted_services.count >= Cmdb::CmdbConstants::CMDB_REQUEST_MAX_LIMIT
          impacted_services = find_impacted_services
          associate_impacted_services(requestable, impacted_services)
        end

        private

        def load_item(item_id)
          current_account.config_items.find(item_id)
        end

        def error_log_params
          super.tap do |hsh|
            hsh[:item_id] = item.id
          end
        end

        attr_reader :requestable, :item, :event_information
      end
    end
  end
end
