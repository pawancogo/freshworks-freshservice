# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      class ServiceRequestMultiturn
        include ServiceBot::Message::Scope
        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PublicHandler
        }.with_indifferent_access

        def initialize(params:)
          @params = params
          @account = Account.current
        end

        def call
          HANDLER[type].new(params: @params).call
        end

        private

        def type
          ((group_scope? && @account.multiturn_support_in_slack_channel?) && (!form_filling_in_progress? || @account.mee_channel_form_filling_disabled?)) ? :public : :private
        end

        def form_filling_in_progress?
          @params.dig(:responses, 0, :intent_meta, :status).eql?('FORM_FILLING_IN_PROGRESS')
        end
      end
    end
  end
end
