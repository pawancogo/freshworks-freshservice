# frozen_string_literal: true

module ServiceBot
  module Message
    module Gchat
      class VaNotConfigured
        include ServiceBot::Message::Scope
        def initialize(params:)
          @params = params
        end

        def call
          post_va_not_configured
        end

        private

        def post_va_not_configured
          ServiceBot::Actions::PostMessage.new(payload: va_not_configured_payload).call
        end

        def va_not_configured_payload
          group_scope? ? payload.channel_payload : payload.dm_payload
        end

        def payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: channel_context,
            template: template
          )
        end

        def template
          group_scope? ? :gchat_va_not_configured_group : :gchat_va_not_configured_dm
        end

        def group_scope?
          @params[:group_id].present?
        end

        def channel_context
          {
            channel_message_id: @params[:channel_message_id],
            channel_thread_id: @params[:channel_thread_id],
            # Full channel requests include client; app_mention / channel_context-only jobs pass realm_workspace_id at top level.
            realm_workspace_id: @params[:realm_workspace_id].presence || @params.dig(:client, :channel_unique_id),
            group_id: @params[:group_id],
            # MessageController merges profile_unique_id as user_email; app_mention channel_context may omit it — resolve from app_users for DM.
            user_email: @params[:user_email].presence || @params.dig(:app_users, 0, :profile, :profile_unique_id),
            channel_type: 'gchat'
          }
        end
      end
    end
  end
end
