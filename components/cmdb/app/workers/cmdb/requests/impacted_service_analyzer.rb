# frozen_string_literal: true

module Cmdb
  module Requests
    class ImpactedServiceAnalyzer < BaseWorker
      sidekiq_options queue: :cmdb_impacted_service_analyser

      def perform(args)
        return unless valid_arguments?(args)
        if args[:transaction_type].eql?('destroy')
          Analyzer::ImpactedServicesReanalyzerService.call(requestable_id: args[:requestable_id], requestable_type: args[:requestable_type], event_information: args[:alert_event_info])
          return
        end
        Analyzer::ImpactedServicesAssociationService.call(requestable_id: args[:requestable_id], requestable_type: args[:requestable_type], item_id: args[:item_id], event_information: args[:alert_event_info])
      end

      private

      def valid_arguments?(args)
        args[:requestable_id] && args[:requestable_type]
      end
    end
  end
end
