# frozen_string_literal: true

module Itam
  module Ticket
    class ImpactedServicesAssociationService < ApplicationService
      include ImpactedServicesAnalyzerHelper

      attr_reader :requestable, :item, :event_information

      def initialize(requestable_id:, requestable_type:, item_id:, item_type:, event_information:)
        @requestable = load_requestable(requestable_id)
        @item_id = item_id
        @event_information = event_information
        @item_type = item_type # refer to Itam::Cmdb::Request::ITEM_TYPE
      end

      def call
        return if requestable.cmdb_impacted_services.count >= Itam::Constants::MAX_IMPACTED_SERVICES_PER_INCIDENT
        impacted_services = find_impacted_services(@item_id, @item_type)
        associate_impacted_services(requestable, impacted_services)
      end

      private

      def error_log_params
        super.tap do |hsh|
          hsh[:item_id] = @item_id
        end
      end
    end
  end
end
