# frozen_string_literal: true
module ServiceBot
  module Gchat
    class LoadingIntentHandler
      include ServiceBot::Message::Scope

      delegate :message_already_sent?, :save_epoch, to: :loading_event

      def initialize(params:)
        @params = params.with_indifferent_access
        @realm_workspace_id = @params.dig(:channel_context, :channel_unique_id)
      end

      def call
        Helpdesk::Utils::LocaleMethods.set_locale
        SidekiqWorker.enqueue(ServiceBot::StreamingEventWorker, info_hash)
      end

      def emit_streaming_event(sequence)
        save_epoch
        I18n.locale = @params[:locale] if @params[:locale].present?
        if stream_id.present?
          ServiceBot::Actions::UpdateMessage.new(payload: typing_payload(sequence)).call
        else
          ServiceBot::Actions::PostMessage.new(payload: typing_payload(sequence)).call
        end
      rescue => e
        Rails.logger.error("Failed to emit gchat streaming event at sequence #{sequence}: #{e.message}")
      end

      def skip_streaming?(sequence)
        condition = message_already_sent? || (sequence > 1 && stream_id.blank?)
        Rails.logger.info("Skipping gchat streaming event for sequence #{sequence} and stream id #{stream_id} as message already sent or stream_id is blank.") if condition
        condition
      end

      def stream_error?(sequence)
        stream_id == ServiceBot::INVALID_STREAM_ID && sequence > 1
      end

      def total_sequences
        ServiceBot::TYPING_EVENTS_COUNT_GCHAT
      end

      def loading_event
        @_loading_event ||= ServiceBot::LoadingEvent.new(channel_context: channel_context)
      end

      def channel_context
        @params[:channel_context].merge(realm_workspace_id: @realm_workspace_id, reference_id: reference_id, stream_id: stream_id)
      end

      def reference_id
        "TYPING:#{@params.dig(:channel_context, :fs_request_id)}"
      end

      def info_hash
        {
          params: @params.merge(locale: I18n.locale),
          handler_class: self.class.name,
          sequence: 1,
          retries: 0
        }
      end

      def typing_payload(sequence)
        payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context,
          template: :gchat_loading_message,
          template_params: typing_message_params(sequence)
        )
        dm_scope? ? payload.dm_payload : payload.channel_payload
      end

      # Generic 4-sequence track shared across intents (per product spec). Reuses the
      # +integrations.service_bot.gchat.loading.wait_a_moment_<n>+ keys already in en.yml.
      def typing_message_params(sequence)
        text = I18n.t("integrations.service_bot.gchat.loading.wait_a_moment_#{sequence}")
        { message: text, notification_text: text }
      end

      def stream_id
        @stream_id ||= BaseRedis.get_key(draft_key).presence
      end

      def draft_key
        Redis::RedisKeys::STREAM_ENTITY % { account_id: Account.current.id, reference_id: reference_id }
      end
    end
  end
end
