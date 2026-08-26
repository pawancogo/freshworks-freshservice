# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class KnowledgeSourceIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          v1_dm: ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V1DmHandler,
          v2_dm: ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::V2DmHandler,
          GROUP: ServiceBot::A3CallbackHandlers::Msteams::KnowledgeSourceIntent::Group
        }.with_indifferent_access.freeze

        def call
          HANDLER[type].new(params: @params).call
        end

        private

        def type
          return dm_type if dm_scope? || (group_scope? && sensitive_solution_articles?)
          scope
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
