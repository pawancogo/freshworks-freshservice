# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      class ContextSwitchMessageBuilder
        include ServiceBot::Message::Scope
        def initialize(params:)
          @params = params
        end

        def call
          return unless group_scope?
          I18n.t('integrations.service_bot.gchat.articles_context_switch_message_second', channel_name: channel_name) if conversational_support_in_channel?
        end

        private

        def conversational_support_in_channel?
          @params.dig(:channel_context, :scope).eql?('GROUP')
        end

        def channel_name
          gchat_channel.present? ? gchat_channel['realm_channel_name'] : 'channel'
        end

        def gchat_channel
          @_gchat_channel ||= gchat_groups&.find { |gchat_group| gchat_group['id'].eql?(@params[:channel_context][:group_id].to_s) }
        end

        def gchat_groups
          @_gchat_groups ||= ServiceBot::Actions::GchatGroups.new.call
        end

        def query_text
          @params[:query_text].truncate(50)
        end
      end
    end
  end
end
