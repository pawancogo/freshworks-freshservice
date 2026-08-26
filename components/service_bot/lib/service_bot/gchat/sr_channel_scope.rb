# frozen_string_literal: true

module ServiceBot
  module Gchat
    class SrChannelScope
      include ServiceBot::Message::Scope

      def initialize(params:)
        @params = params
        @account = Account.current
      end

      def call
        return unless group_scope?
        post_ask_user_to_check_dm
      end

      private

      def group_scope?
        @params.dig(:channel_context, :scope).eql?('GROUP')
      end

      def post_ask_user_to_check_dm
        ServiceBot::Actions::PostMessage.new(payload: payload).call
      end

      def payload
        ServiceBot::Actions::MessagePayloadFactory.new(
          context: @params[:channel_context],
          template: :gchat_simple_message,
          template_params: {
            message: I18n.t('answer_bot.templates.conversational_sr_dm_message')
          }
        ).channel_payload
      end
    end
  end
end
