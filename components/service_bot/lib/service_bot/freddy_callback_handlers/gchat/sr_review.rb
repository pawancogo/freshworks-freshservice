# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      class SrReview
        include ServiceBot::FreddyCallbackHandlers::SrFormStatus
        include ServiceBot::Message::Scope
        include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Gchat::SrReviewIntent::PublicHandler
        }.freeze

        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          if valid?
            HANDLER[type].new(params: @params).call
          else
            send_feedback
            ServiceBot::FreddyCallbackHandlers::Gchat::SrPartialFormFill.new(params: params_with_form_fill_status).call
          end
        end

        private

        def type
          private? ? :private : :public
        end

        def private?
          dm_scope? || item.private_item?
        end

        def item
          @_item ||= @account.catalog_items.find_by(id: @params.dig(:responses, 0, :intent_meta, :service_item_id))
        end
      end
    end
  end
end
