# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FormFallbackIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        FORM_FALLBACK_HANDLER = {
          v1_dm: ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::V1DmHandler,
          v2_dm: ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::V2DmHandler,
          GROUP: ServiceBot::A3CallbackHandlers::Msteams::FormFallbackIntent::Group
        }.with_indifferent_access

        def call
          item.present? ? FORM_FALLBACK_HANDLER[type].new(params: @params).call : post_item_not_found
        end

        private

        def post_item_not_found
          ServiceBot::A3CallbackHandlers::Msteams::UnknownIntent.new(params: @params).call
        end

        def type
          private? ? dm_type : :GROUP
        end

        def dm_type
          v2_account? ? :v2_dm : :v1_dm
        end

        def v2_account?
          Account.current.msteams_v2_account?
        end

        def private?
          return false if @account.mee_channel_form_filling_disabled? && group_scope?
          dm_scope? || !(@account.conversational_support_in_msteams_channel? || @account.chat_ai_agent_studio_enabled?) || !complex_form? || (complex_form? && item.private_item?)
        end

        def complex_form?
          form_completion_type.eql?('COMPLEX')
        end

        def catalog_id
          service_item_data[:catalog_id]
        end

        def item
          @_item ||= catalog_item_from_service_item_data
        end
      end
    end
  end
end
