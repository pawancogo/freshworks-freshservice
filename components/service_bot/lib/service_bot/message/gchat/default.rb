# frozen_string_literal: true

module ServiceBot
  module Message
    module Gchat
      class Default
        def initialize(params:)
          @params = params
        end

        def call
          post_message
        end

        private

        def post_message
          return if skip_notify?
          ServiceBot::Actions::PostMessage.new(payload: message_payload).call
        end

        # Mirror Slack::Message::Default — avoid spamming group threads for no-mention MESSAGE_RECEIVED.
        def skip_notify?
          group_scope? && @params[:event].eql?('MESSAGE_RECEIVED')
        end

        def message_payload
          group_scope? ? payload.channel_payload : payload.dm_payload
        end

        def payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: context,
            template: :gchat_simple_message,
            template_params: template_params
          )
        end

        # gchat_templates/gchat_simple_message — requires :message (decoratedText body).
        def template_params
          { message: @params[:message].to_s }
        end

        def group_scope?
          @params[:group_id].present?
        end

        def context
          {
            channel_message_id: @params[:channel_message_id],
            channel_thread_id: @params[:channel_thread_id],
            realm_workspace_id: @params.dig(:client, :channel_unique_id),
            group_id: @params[:group_id],
            user_email: @params[:user_email],
            channel_type: 'gchat'
          }
        end
      end
    end
  end
end
