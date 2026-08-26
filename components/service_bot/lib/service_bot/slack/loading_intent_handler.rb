# frozen_string_literal: true
module ServiceBot
  module Slack
    class LoadingIntentHandler
      include ServiceBot::Message::Scope

      def initialize(params:)
        @params = params.with_indifferent_access
        @realm_workspace_id = @params.dig(:channel_context, :channel_unique_id)
      end

      def call
        Helpdesk::Utils::LocaleMethods.set_locale
        if Account.current.mee_slack_streaming?
          SidekiqWorker.enqueue(ServiceBot::StreamingEventWorker, info_hash)
        else
          post_typing_event
        end
      end

      def post_typing_event
        return if message_already_sent?
        save_epoch
        send_typing_event
      end

      def message_already_sent?
        loading_event.message_already_sent?
      end

      def save_epoch
        loading_event.save_epoch
      end

      def send_typing_event
        ServiceBot::Actions::PostMessage.new(payload: typing_event_payload).call
      end

      def loading_event
        @_loading_event ||= ServiceBot::LoadingEvent.new(channel_context: channel_context)
      end

      def typing_event_payload
        payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context,
          template: :simple_message,
          template_params: {
            message: "_#{I18n.t('integrations.slack_template.wait_a_moment')}_",
            notification_text: I18n.t('integrations.slack_template.wait_a_moment')
          }
        )
        dm_scope? ? payload.dm_payload : payload.channel_payload
      end

      def channel_context
        if Account.current.mee_slack_streaming?
          @params[:channel_context].merge(realm_workspace_id: @realm_workspace_id, reference_id: reference_id, stream_id: stream_id)
        else
          @params[:channel_context].merge(realm_workspace_id: @realm_workspace_id)
        end
      end

      def emit_streaming_event(sequence)
        save_epoch
        I18n.locale = @params[:locale] if @params[:locale].present?
        if stream_id.present?
          ServiceBot::Actions::UpdateMessage.new(payload: typing_payload(sequence)).call
        else
          ServiceBot::Actions::PostMessage.new(payload: typing_payload(sequence)).call
        end
      end

      def typing_payload(sequence)
        payload = ServiceBot::Actions::MessagePayloadFactory.new(
          context: channel_context,
          template: :simple_message,
          template_params: {
            message: "_#{I18n.t("answer_bot.templates.wait_a_moment_#{sequence}")}_",
            notification_text: I18n.t("answer_bot.templates.wait_a_moment_#{sequence}")
          }
        )
        dm_scope? ? payload.dm_payload : payload.channel_payload
      end

      def reference_id
        "TYPING:#{@params.dig(:channel_context, :fs_request_id)}"
      end

      def stream_error?(sequence)
        stream_id == ServiceBot::INVALID_STREAM_ID && sequence > 1
      end

      def stream_id
        @stream_id ||= BaseRedis.get_key(draft_key).presence
      end

      def draft_key
        Redis::RedisKeys::STREAM_ENTITY % { account_id: Account.current.id, reference_id: reference_id }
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
