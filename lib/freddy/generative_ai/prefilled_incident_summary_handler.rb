# frozen_string_literal: true
module Freddy
  module GenerativeAi
    class PrefilledIncidentSummaryHandler
      include Redis::OthersRedis

      def initialize(params:)
        @params = params.with_indifferent_access
        @conversation_id = @params.dig("context", "conversation_id")
        @account = Account.current
        @user = User.current
      end

      def call
        save_incident_summary_to_redis
      end

      private

      def save_incident_summary_to_redis
        serialized_messages = serializable_messages
        return if serialized_messages.blank? || draft_key.blank?
        BaseRedis.set_key_and_expiry(draft_key, serialized_messages.to_json, 24.hours.to_i)
      end

      def draft_key
        @draft_key ||= begin
          return nil if @account.nil? || @user.nil? || @conversation_id.nil?
          Redis::RedisKeys::PREFILLED_INCIDENT_SUMMARY % { account_id: @account.id, user_id: @user.id, conversation_id: @conversation_id }
        end
      end

      def messages
        @messages ||= @params.dig("messages")
      end

      def serializable_messages
        return messages.to_unsafe_h if messages.respond_to?(:to_unsafe_h)
        messages
      end

      def error_details
        @params.dig("error")
      end
    end
  end
end
