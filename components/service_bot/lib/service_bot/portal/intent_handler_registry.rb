# frozen_string_literal: true

module ServiceBot
  module Portal
    class IntentHandlerRegistry
      HANDLERS = {
        simple_message: ServiceBot::Portal::Handlers::SimpleMessageHandler,
        solution_article: ServiceBot::Portal::Handlers::SolutionArticleHandler,
        create_service_request: ServiceBot::Portal::Handlers::CreateServiceRequestHandler,
        sr_partial_form_fill: ServiceBot::Portal::Handlers::SrFormFillHandler,
        sr_complex_form_fill: ServiceBot::Portal::Handlers::SrFormFillHandler,
        tickets_list: ServiceBot::Portal::Handlers::TicketsListHandler,
        approvals_list: ServiceBot::Portal::Handlers::ApprovalsListHandler,
        knowledge_source: ServiceBot::Portal::Handlers::KnowledgeSourceHandler
      }.freeze

      def self.fetch(template_name)
        HANDLERS.fetch(template_name)
      end
    end
  end
end
