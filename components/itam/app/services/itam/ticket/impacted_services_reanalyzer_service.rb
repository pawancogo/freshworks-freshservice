# frozen_string_literal: true

module Itam
  module Ticket
    class ImpactedServicesReanalyzerService < ApplicationService
      include ImpactedServicesAnalyzerHelper

      def initialize(requestable_id:, requestable_type:, event_information:)
        @requestable = load_requestable(requestable_id)
        @event_information = event_information
      end

      def call
        impacted_service_ids = reanalyze_impacted_services
        dissociate_missing_services(requestable, impacted_service_ids)
        associate_impacted_services(requestable, impacted_service_ids)
      end

      private

      attr_reader :requestable, :event_information

      def reanalyze_impacted_services
        impacted_service_ids = Set.new
        requestable.cmdb_requests.non_impacted_itam_services.find_each(batch_size: 300) do |request|
          impacted_service_ids.merge(find_impacted_services(request.item_id, request.item_type))
          break if impacted_service_ids.length >= Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT
        end
        impacted_service_ids.to_a
      end
    end
  end
end
