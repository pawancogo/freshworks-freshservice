# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class FormFallbackIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        FORM_FALLBACK_HANDLER = {
          DM: ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Dm,
          GROUP: ServiceBot::A3CallbackHandlers::Slack::FormFallbackIntent::Group
        }.with_indifferent_access

        def call
          item.present? ? FORM_FALLBACK_HANDLER[type].new(params: @params).call : post_item_not_found
        end

        private

        def post_item_not_found
          ServiceBot::A3CallbackHandlers::Slack::UnknownIntent.new(params: @params).call
        end

        def type
          private? ? :DM : :GROUP
        end

        def private?
          return false if @account.mee_channel_form_filling_disabled? && group_scope?
          dm_scope? || !(@account.multiturn_support_in_slack_channel? || @account.chat_ai_agent_studio_enabled?) || !complex_form? || (complex_form? && item.private_item?)
        end

        def complex_form?
          form_completion_type.eql?('COMPLEX')
        end

        def item
          @_item ||= catalog_item_from_service_item_data
        end
      end
    end
  end
end
