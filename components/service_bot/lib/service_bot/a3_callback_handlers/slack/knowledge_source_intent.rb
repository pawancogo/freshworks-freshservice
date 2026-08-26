# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      class KnowledgeSourceIntent < ServiceBot::A3CallbackHandlers::BaseIntent
        HANDLER = {
          DM: ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Dm,
          GROUP: ServiceBot::A3CallbackHandlers::Slack::KnowledgeSourceIntent::Group
        }.with_indifferent_access.freeze

        def call
          HANDLER[type].new(params: @params).call
        end

        private

        # Group channel: if any cited article is non–workspace-visible or external, route to DM
        def type
          return 'DM' if dm_scope? || (group_scope? && sensitive_solution_articles?)
          scope
        end
      end
    end
  end
end
