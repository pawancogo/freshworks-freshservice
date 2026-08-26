# frozen_string_literal: true

module Itam
  module BusinessService
    class ServiceHealthStatusUpdaterWorker < BaseWorker
      sidekiq_options queue: :asset_health_status

      def perform(args)
        if item_id = args[:item_id]
          call(item_id)
        elsif args[:item_ids]
          args[:item_ids].each do |item_id|
            call(item_id)
          end
        end
      end

      private

      def call(item_id)
        begin
          set_system_user
          response = Itam::Services::Cmdb::BusinessServiceWriter.new.post({ id: item_id, health_status: get_health_status(item_id) })
          Rails.logger.info("message=health status update call completed, service_id=#{item_id}, response=#{response}")
        rescue => e
          Rails.logger.error("message=exception occurred during health status update, account_id=#{Account.current.id}, item_id=#{item_id},
            exception_message=#{e.message}, backtrace=#{e.backtrace.take(10)}")
        end
      end

      def get_health_status(item_id)
        Sharding.run_on_replica do
          ticket_exists?(item_id) ? Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES[:needs_attention] : Itam::Constants::BUSINESS_SERVICE_HEALTH_STATUSES[:operational]
        end
      end

      def ticket_exists?(item_id)
        if Account.current.features_included?(:major_incident)
          # open, high/urgent priority, major incidents with impacted services created in last 90 days
          Account.current.tickets.with_impacted_itam_services(item_id).incidents_and_major_incidents.created_in(90.days.ago).open_visible_tickets.high_or_urgent_priority.exists?
        else
          Account.current.tickets.with_impacted_itam_services(item_id).incidents.created_in(90.days.ago).open_visible_tickets.high_or_urgent_priority.exists?
        end
      end

      def set_system_user
        Account.current.system_user_from_cache.make_current
      end
    end
  end
end
