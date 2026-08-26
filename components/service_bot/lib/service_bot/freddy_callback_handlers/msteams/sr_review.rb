# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      class SrReview
        include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
        include ServiceBot::FreddyCallbackHandlers::SrFormStatus
        include ServiceBot::Message::Scope
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Msteams::SrReviewIntent::PublicHandler
        }

        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          if valid?
            notify_user
          else
            send_feedback
            ServiceBot::FreddyCallbackHandlers::Msteams::SrPartialFormFill.new(params: params_with_form_fill_status).call
          end
        end

        private

        def notify_user
          HANDLER[type].new(params: @params).call
        end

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
