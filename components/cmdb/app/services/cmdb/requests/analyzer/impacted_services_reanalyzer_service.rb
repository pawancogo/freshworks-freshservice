# frozen_string_literal: true

module Cmdb
  module Requests
    module Analyzer
      class ImpactedServicesReanalyzerService < ApplicationService
        include ImpactedServicesAnalyzerHelper

        def initialize(requestable_id:, requestable_type:, event_information:)
          @requestable = load_requestable(requestable_id, requestable_type)
          @event_information = event_information
        end

        def call
          impacted_service_ids = reanalyze_imapcted_services
          dissociate_missing_services(requestable, impacted_service_ids)
          associate_impacted_services(requestable, impacted_service_ids)
        end

        private

        attr_reader :requestable, :event_information

        def reanalyze_imapcted_services
          impacted_service_ids = Set.new
          requestable.cmdb_impacted_assets.non_impacted_service_analyzer_requests.includes(:item).find_each(batch_size: 300) do |request|
            impacted_service_ids.merge(find_impacted_services(request.item))
            break if impacted_service_ids.length >= Cmdb::CmdbConstants::CMDB_REQUEST_MAX_LIMIT
          end
          impacted_service_ids.to_a
        end
      end
    end
  end
end
