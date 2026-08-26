# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      class SrPartialFormFill
        include ServiceBot::Message::Scope
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFillIntent::PublicHandler
        }

        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          item.present? ? HANDLER[type].new(params: @params).call : post_item_not_found
        end

        private

        def type
          private? ? :private : :public
        end

        def private?
          dm_scope? || !create_service_request_complex_form? || (create_service_request_complex_form? && item.private_item?)
        end

        def item
          @_item ||= @account.catalog_items.find_by(id: @params.dig(:responses, 0, :intent_meta, :service_item_id))
        end

        def post_item_not_found
          ServiceBot::FreddyCallbackHandlers::Msteams::UnknownIntent.new(params: @params.merge( { message: I18n.t('answer_bot.templates.item_not_found'), hide_feedback_buttons: true })).call
        end

        def create_service_request_complex_form?
          @params.dig(:responses, 0, :intent_type).eql?('create_service_request_complex_form')
        end
      end
    end
  end
end
