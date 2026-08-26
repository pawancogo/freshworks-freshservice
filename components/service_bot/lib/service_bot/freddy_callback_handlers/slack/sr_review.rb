# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      class SrReview
        include ServiceBot::FreddyCallbackHandlers::SrFormStatus
        include ServiceBot::Message::Scope
        include ServiceBot::FreddyCallbackHandlers::SrReviewHelper
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Slack::SrReviewIntent::PublicHandler
        }

        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          if valid?
            HANDLER[type].new(params: @params).call
          else
            send_feedback
            ServiceBot::FreddyCallbackHandlers::Slack::SrPartialFormFill.new(params: params_with_form_fill_status).call
          end
        end

        private

        def type
          private? ? :private : :public
        end

        def private?
          return false if @account.mee_channel_form_filling_disabled? && group_scope?

          dm_scope? || !@account.multiturn_support_in_slack_channel? || item.private_item?
        end

        def item
          @_item ||= @account.catalog_items.find_by(id: @params.dig(:responses, 0, :intent_meta, :service_item_id))
        end
      end
    end
  end
end
