# frozen_string_literal: true
module ServiceBot
  module Msteams
    class LoadingIntentHandler
      def initialize(params:)
        @params = params.with_indifferent_access
      end

      def call
        Account.current.msteams_v2_account? && Helpdesk::Utils::LocaleMethods.set_locale # setting locale based on the current user
        if Account.current.mee_msteams_streaming?
          SidekiqWorker.enqueue(ServiceBot::StreamingEventWorker, info_hash)
        else
          post_typing_event
        end
      end

      def post_typing_event
        return if message_already_sent?
        save_epoch
        post_typing_event_to_dm
      end

      def message_already_sent?
        loading_event.message_already_sent?
      end

      def save_epoch
        loading_event.save_epoch
      end

      def post_typing_event_to_dm
        if Account.current.mee_msteams_copilot_dm? && group_chat_conversation?
          ServiceBot::Actions::PostMessage.new(payload: copilot_loading_payload).call
        else
          ServiceBot::Actions::V1::PostMessage.new(payload: typing_event_payload).call
        end
      end

      def group_chat_conversation?
        @params[:channel_context][:ext_conversation_type] == 'groupChat' && @params[:channel_context][:ext_conversation_id].present?
      end

      def copilot_loading_payload
        ServiceBot::Actions::MessagePayloadFactory.new(context: @params[:channel_context], template: :text_message, template_params: {message: "_#{I18n.t('integrations.slack_template.wait_a_moment')}_"}).teams_dm_payload
      end

      def loading_event
        @_loading_event ||= ServiceBot::LoadingEvent.new(channel_context: @params[:channel_context])
      end

      def typing_event_payload
        ServiceBot::Message::PayloadFactory.new(values: "_#{I18n.t('integrations.slack_template.wait_a_moment')}_", type: :text, to: ServiceBot.email_from_params(@params), params: @params).call
      end

      def emit_streaming_event(sequence)
        save_epoch
        ServiceBot::Actions::StreamLoadingMessage.new(params: @params, sequence: sequence, stream_id: stream_id).call
      rescue => e
        Rails.logger.error("Failed to emit streaming event at sequence #{sequence}: #{e.message}")
      end

      def stream_error?(sequence)
        stream_id == ServiceBot::INVALID_STREAM_ID && sequence > 1
      end

      def stream_id
        BaseRedis.get_key(draft_key).presence
      end

      def draft_key
        Redis::RedisKeys::STREAM_ENTITY % { account_id: Account.current.id, reference_id: "TYPING:#{@params.dig(:channel_context, :fs_request_id)}" }
      end

      def skip_streaming?(sequence)
        condition = message_already_sent? || (sequence > 1 && stream_id.blank?)
        Rails.logger.info("Skipping streaming event for sequence #{sequence} and stream id #{stream_id} as message already sent or stream_id is blank.") if condition
        condition
      end

      def info_hash
        {
          params: @params.merge(locale: I18n.locale),
          handler_class: self.class.name,
          sequence: 1,
          retries: 0
        }
      end
    end
  end
end
