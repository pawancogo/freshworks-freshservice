# frozen_string_literal: true
class MetricsService
  # This service handles the metrics based on the handler
  # By default, this service sends data to analytics and Baikal

  HANDLER_TYPE = {
    translator: Copilot::TranslatorMetricsHandler,
    auto_translate: Copilot::AutoTranslateMetricsHandler,
    freddy_page: Freddy::Instrumentation::FreddyPageHandler,
    kb_insights: Freddy::Instrumentation::KbInsightsHandler,
    response_suggester: Copilot::ResponseSuggesterMetricsHandler,
    similar_incident_suggester: Copilot::SimilarIncidentSuggesterMetricsHandler,
    ticket_summary: Copilot::SummaryGeneratorMetricsHandler,
    ticket_field_suggester: Copilot::TicketFieldSuggesterMetricsHandler,
    writing_assistant: Copilot::WritingAssistantMetricsHandler,
    freddy_pir: Copilot::PirMetricsHandler,
    single_click_copilot_license_assignment: Freddy::Instrumentation::SingleClickCopilotAssignmentMetricHandler
  }.with_indifferent_access

  def initialize(params:)
    @params = params
    @feature_name = params[:feature_name]
  end

  def call
    HANDLER_TYPE[@feature_name].new(params: @params).call
  end
end
