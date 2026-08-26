# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FeedbackIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          v1_dm: ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent::V1DmHandler,
          v2_dm: ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent::V2DmHandler,
          GROUP: ServiceBot::A3CallbackHandlers::Msteams::FeedbackIntent::Group
        }.with_indifferent_access.freeze

        def call
          HANDLER[type].new(params: @params).call
        end

        private

        def type
          dm_scope? ? dm_type : scope
        end

        def dm_type
          v2_account? ? :v2_dm : :v1_dm
        end

        def v2_account?
          Account.current.msteams_v2_account?
        end
      end
    end
  end
end
