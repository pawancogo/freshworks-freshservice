# frozen_string_literal: true

module ServiceBot
  module Collaboration
    module TemplateParamsFactory
      TEMPLATE_PARAMS =
        {
          ms_teams: ServiceBot::Msteams::Collaboration::TemplateParams,
          slack: ServiceBot::Slack::Collaboration::TemplateParams
        }.with_indifferent_access

      def template_params(context_item, tool)
        TEMPLATE_PARAMS[tool].new(context_item).template_params
      end
    end
  end
end
