# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      class SrPartialFormFill
        include ServiceBot::Message::Scope
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFillIntent::PublicHandler
        }

        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          item.present? ? HANDLER[type].new(params: @params).call : post_item_not_found
        end

        private

        def item
          @_item ||= @account.catalog_items.find_by(id: @params.dig(:responses, 0, :intent_meta, :service_item_id))
        end

        def type
          private? ? :private : :public
        end

        def private?
          return false if @account.mee_channel_form_filling_disabled? && group_scope?
          dm_scope? || !@account.multiturn_support_in_slack_channel? || !create_service_request_complex_form? || (create_service_request_complex_form? && item.private_item?)
        end

        def create_service_request_complex_form?
          @params.dig(:responses, 0, :intent_type).eql?('create_service_request_complex_form')
        end

        def post_item_not_found
          ServiceBot::FreddyCallbackHandlers::Slack::UnknownIntent.new(params: @params.merge( { message: I18n.t('answer_bot.templates.item_not_found'), hide_feedback_buttons: true })).call
        end
      end
    end
  end
end
