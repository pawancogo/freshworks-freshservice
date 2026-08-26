# frozen_string_literal: true

module Karafka
  module Freddy
    class CopilotMetricService < ApplicationService
      def initialize(event:, payload:)
        @event = event
        @payload = payload
      end

      def call
        return if model_properties.blank?
        save_monthly_metrics
      end

      private

      def model_properties
        @model_properties ||= @payload['model_properties']
      end

      def month
        @month ||= model_properties['month']
      end

      def feature_assisted_ticket_counts
        @feature_assisted_ticket_counts ||= ::Freddy::CopilotConstants::TIME_SAVINGS.keys.each_with_object({}) do |feature_name, feature_object|
          feature_object[:"#{feature_name}_count"] = model_properties["#{feature_name}_count"].to_i
        end
      end

      def total_assisted_tickets
        @total_assisted_tickets ||= feature_assisted_ticket_counts.values.sum
      end

      def total_time_saved_minutes
        @total_time_saved_minutes ||= ::Freddy::CopilotConstants::TIME_SAVINGS.sum do |feature_name, minutes|
          feature_assisted_ticket_counts[:"#{feature_name}_count"] * minutes
        end
      end

      def time_saved_hours
        @time_saved_hours ||= (total_time_saved_minutes / 60.0).round
      end

      def build_metrics_hash
        {
          total_assisted_tickets: total_assisted_tickets,
          time_saved_minutes: total_time_saved_minutes,
          time_saved_hours: time_saved_hours,
          total_assisted_tickets_formatted: ::Freddy::CopilotMetricHelper.format_ticket_count(total_assisted_tickets),
          time_saved_hours_formatted: ::Freddy::CopilotMetricHelper.format_hours(time_saved_hours),
          created_at: Time.zone.now.iso8601,
          month: month
        }.merge(feature_assisted_ticket_counts)
      end

      def save_monthly_metrics
        return if Account.current.used_co_pilot_count < ::Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD
        redis_key = Redis::RedisKeys::COPILOT_METRIC_CALCULATION_STATS % { account_id: Account.current.id }
        BaseRedis.save_full_hash_in_key_with_expiry(redis_key, build_metrics_hash, ::Freddy::CopilotConstants::METRIC_REDIS_TTL)
        Rails.logger.info "[CopilotMetricService] Successfully stored copilot metrics for account #{Account.current.id}, month: #{month}"
      end
    end
  end
end
