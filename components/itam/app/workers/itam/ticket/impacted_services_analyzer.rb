# frozen_string_literal: true
module Itam
  module Ticket
    class ImpactedServicesAnalyzer < BaseWorker
      sidekiq_options queue: :cmdb_impacted_service_analyser

      def perform(args)
        begin
          return unless valid_arguments?(args)
          set_system_user
          if args[:transaction_type].eql?('destroy')
            Ticket::ImpactedServicesReanalyzerService.call(requestable_id: args[:requestable_id], requestable_type: args[:requestable_type], event_information: args[:alert_event_info])
          else
            Ticket::ImpactedServicesAssociationService.call(requestable_id: args[:requestable_id], requestable_type: args[:requestable_type], item_id: args[:item_id], item_type: args[:item_type], event_information: args[:alert_event_info])
          end
        rescue => e
          Rails.logger.error("account_id=#{Account.current.id}, requestable_id=#{args[:requestable_id]}, requestable_type=#{args[:requestable_type]}, message=exception occurred during impact analysis, error_message=#{e.message}, backtrace=#{e.backtrace.take(1)}")
        end
      end

      private

      def valid_arguments?(args)
        args[:requestable_id].present? && args[:requestable_type].present?
      end

      def set_system_user
        Account.current.system_user_from_cache.make_current
      end
    end
  end
end
