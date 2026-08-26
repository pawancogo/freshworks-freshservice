# frozen_string_literal: true
module Freddy
  class CopilotReportsGenerate
    COPILOT_FEATURES = Freddy::CopilotConstants::COPILOT_FEATURES
    FLAGGED_FEATURES = Freddy::CopilotConstants::FLAGGED_FEATURES
    FEATURE_TYPE_IDS = Freddy::CopilotConstants::FEATURE_TYPE_IDS

    def initialize(params:)
      @params = params.with_indifferent_access
      @context = @params[:context] || {}
      @user_id = @context['user_id'] || @params[:user_id]
      User.find_by(id: @user_id)&.make_current
      @action = @context['action'] || @params[:action]
      @intent = @context['intent'] || @params[:intent]
      @context_type = @context['context_type'] || @params[:context_type]
      @ticket_id = @context['ticket_id'] || @params[:ticket_id]
      @article_id = @context['article_id'] || @params[:article_id]
    end

    def call
      Freddy::GenerativeAi::PushToCentral.new(model_properties: copilot_model_properties).call unless skip_report_generation?
    end

    private

    def skip_report_generation?
      # Skip if context_type is not a copilot feature (e.g., lang_detect, lang_translate)
      return true unless COPILOT_FEATURES.key?(@context_type)
      false
    end

    def copilot_model_properties
      properties = {
        id: User.current.id,
        feature_type: COPILOT_FEATURES[@context_type],
        feature_type_id: FEATURE_TYPE_IDS[@context_type],
        action: @action,
        intent: @intent,
        copilot_usage_workspace: workspace_id
      }
      if ticket
        properties[:module_id] = ticket.id
        properties[:module_name] = 'Ticket'
      end
      if @article_id
        properties[:module_id] = @article_id
        properties[:module_name] = 'Solution'
      end
      properties
    end

    def ticket
      @_ticket ||= Account.current.tickets.find_by(display_id: @ticket_id)
    end

    def workspace_id
      return ticket.workspace_id if ticket
      return article.workspace_id if article
      return default_workspace_id if Workspace.single_workspace_mode
      nil
    end

    def default_workspace_id
      Workspace.primary_workspace&.display_id || Workspace.primary_workspace_display_id
    end

    def article
      @_article ||= @article_id.present? ? Account.current.solution_articles.find_by(id: @article_id) : nil
    end
  end
end
