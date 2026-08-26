# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      class ServiceRequestMultiturn
        include ServiceBot::Message::Scope

        def initialize(params:)
          @params = params
        end

        HANDLER = {
          private: ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PrivateHandler,
          public: ServiceBot::FreddyCallbackHandlers::Msteams::SrMultiturnIntent::PublicHandler
        }.with_indifferent_access

        def call
          HANDLER[type].new(params: @params).call
        end

        private

        def type
          (dm_scope? || form_filling_in_progress?) ? :private : :public
        end

        def form_filling_in_progress?
          @params.dig(:responses, 0, :intent_meta, :status).eql?('FORM_FILLING_IN_PROGRESS')
        end
      end
    end
  end
end
