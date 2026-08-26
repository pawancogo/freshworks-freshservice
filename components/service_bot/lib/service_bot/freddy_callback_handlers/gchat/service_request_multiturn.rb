# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      class ServiceRequestMultiturn
        include ServiceBot::Message::Scope

        def initialize(params:)
          @params = params
          @account = Account.current
        end

        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Gchat::SrMultiturnIntent::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Gchat::SrMultiturnIntent::PublicHandler
        }.with_indifferent_access

        def call
          HANDLER[type].new(params: @params).call
        end

        private

        def type
          (group_scope? && (!form_filling_in_progress?)) ? :public : :private
        end

        def form_filling_in_progress?
          @params.dig(:responses, 0, :intent_meta, :status).eql?('FORM_FILLING_IN_PROGRESS')
        end
      end
    end
  end
end
