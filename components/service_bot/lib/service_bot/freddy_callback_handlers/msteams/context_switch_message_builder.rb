# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      class ContextSwitchMessageBuilder
        include ServiceBot::Message::Scope

        def initialize(params:)
          @params = params
        end

        def call
          return unless conversation_support_in_msteams?
          (team_name.present? && channel_name.present?) ? context_switch_message_with_team_name : default_context_switch_message
        end

        private

        def context_switch_message_with_team_name
          I18n.t('answer_bot.templates.teams_context_switch_message', team_name: team_name, channel_name: channel_name, user_name: User.current.name, query: context_switch_query)
        end

        def default_context_switch_message
          I18n.t('answer_bot.templates.teams_default_context_switch_message', user_name: User.current.name, query: context_switch_query)
        end

        def context_switch_query
          @params[:query_text] || @params.dig(:intent_params, :messages, 0, :annotations, 0, :data, :label)
        end

        def conversation_support_in_msteams?
          group_scope? && (Account.current.conversational_support_in_msteams_channel? || Account.current.chat_ai_agent_studio_enabled?)
        end

        def team_name
          @_team_name ||= ServiceBot::Msteams::TeamName.new(params: { group_parent_id: group_parent_id }).call
        end

        def channel_name
          @_channel_name ||= ServiceBot::Msteams::ChannelName.new(params: { team_channel_id: team_channel_id, group_parent_id: group_parent_id }).call
        end

        def group_parent_id
          @params.dig(:channel_context, :group_parent_id)
        end

        def team_channel_id
          @params.dig(:channel_context, :group_id)
        end
      end
    end
  end
end
