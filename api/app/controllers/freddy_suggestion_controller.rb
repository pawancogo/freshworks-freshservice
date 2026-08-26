# frozen_string_literal: true
class FreddySuggestionController < ApiApplicationController
  include PredictiveIntelligence::Freddy
  include PredictiveIntelligence::Constants
  include DefaultLocaleConcern
  include Ticket::FreddyTicketsHelper
  include FreddyConfigs
  include Freddy::FreddyCopilotMetricsConcern

  before_action :load_workspace_id
  before_action :business_agent_check, only: [:fetch_similar_ticket_suggestions, :fetch_similar_ticket_details]

  def fetch_freddy_suggestions
    if !SUGGESTION_TYPE_BY_API_PARAMS[params[:include]].eql?(SUGGESTION_TYPE_BY_NAME['similar_incidents']) || predictive_intelligence_config.blank? || (unaccessible_ws)
      @response_data = {}
    else
      @response_data = get_suggestions
    end
    render '/response'
  end

  def suggestion_feedback
    args = {}
    args[:feedback_obj] = params['feedbacks']
    args[:ticket_id] = @item.id
    SidekiqWorker.enqueue(PredictiveIntelligence::PiWorker::Feedback, args)
    head :no_content
  end

  def fetch_similar_ticket_suggestions
    if FreddyConfigs.similar_incident_suggester_enabled?
      catalog_item_ids = @item.requested_catalog_items.map(&:item_id) if @item.service_request?
      response = get_similar_ticket_suggestions(@item.account_id, @item, catalog_item_ids)
      log_and_render_errors(response) and return unless response.success?
      @response_data = Freddy::SimilarTickets.new(ml_response: response.body, item: @item).fetch_suggestions
      push_copilot_metrics
      push_similar_ticket_suggestion({ ml_response: response.body, acl_applied: @response_data[:similar_ticket_suggestions], ticket_id: @item.id })
      cache_similar_ticket_ids(@response_data[:similar_ticket_suggestions][:resolved]) if Account.current.mee_sts_improvements?
    else
      @response_data = {}
    end
    render '/response'
  end

  def fetch_similar_ticket_details
    tickets = Freddy::SimilarTickets.get_permissible_tickets(params['ticket_ids'].split(','), :display_id, @item, SIMILAR_TICKET_PRELOAD_ASSOCIATIONS)
    render_view(::Ticket::TicketBlueprint, tickets, 200, {view: :similar_ticket_details_view})
  end

  private

  def scoper
    current_account.tickets
  end

  def load_object
    @item = scoper.find_by(display_id: params[:id])
    log_and_render_404 unless @item
  end

  def allowed_to_access?
    return true if super
    current_action?('fetch_freddy_suggestions') && current_account.freddy_copilot_exception?
  end

  # todo cleanup
  def freddy_similar_incident_suggestions
    @freddy_similar_incident_suggestions ||= get_freddy_similar_incident_suggestions(@item.account_id, @item.id)
  end

  # todo cleanup
  def get_similar_incident_suggestions
    return [] unless freddy_similar_incident_suggestions&.key?('similar_incidents')
    suggested_tkt_ids = freddy_similar_incident_suggestions['similar_incidents'].map { |tkt_id| tkt_id['id'].to_i }
    suggested_tkt_ids.delete(@item.id)
    suggested_tickets = ws_similar_tickets(suggested_tkt_ids)
    si_view = :similar_incidents_private_api
    suggested_ticket_objects = ::Ticket::TicketBlueprint.render_as_hash(suggested_tickets, view: si_view, select_fields: [:status, :assigned_to, :description])
    suggested_ticket_objects
  end

  def get_suggestions
    pi_suggestions = {}
    if predictive_intelligence_config.dig('ticket_response_suggestion', 'similar_incidents', 'state')
      pi_suggestions[:similar_incidents] = get_similar_incident_suggestions
      pi_suggestions[:similar_incident_trace_id] = freddy_similar_incident_suggestions&.dig('trace_id')
      push_copilot_to_central if pi_suggestions[:similar_incidents].present?
    end
    return pi_suggestions
  end

  def predictive_intelligence_config
    @predictive_intelligence_config ||= Config.predictive_intelligence_config&.with_indifferent_access
  end

  def load_workspace_id
    @workspace_id = Workspace.multi_workspace_mode? ? params[:workspace_id] : Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end

  # todo cleanup
  def ws_similar_tickets(suggested_tkt_ids)
    current_account.tickets.visible.permissible(current_user).where(id: suggested_tkt_ids, workspace_id: @workspace_id).includes(:ticket_status, :responder, :group, :ticket_body).select(:id, :display_id, :subject, :ticket_type, :status, :responder_id, :group_id, :workspace_id)
  end

  def feature_name
    :predictive_intelligence
  end

  def unaccessible_ws
    return true if @workspace_id.blank?
    @accessible_ws ||= User.current.user_workspaces_exclude_global(:manage_tickets).map(&:display_id)
    @accessible_ws.exclude?(@workspace_id.to_i)
  end

  def copilot_model_properties
    {
      id: User.current.id,
      feature_type: Freddy::CopilotConstants::FEATURE_TYPES[:STS],
      feature_type_id: Freddy::CopilotConstants::FEATURE_TYPE_IDS[:similar_incident_suggester],
      action: Freddy::CopilotConstants::STS_ACTIONS[:SUGGESTION_AVAILABLE],
      module_id: @item.id,
      module_name: 'Ticket',
      copilot_usage_workspace: @item.workspace_id
    }
  end

  def push_copilot_metrics
    return unless suggestions_present?
    log_copilot_metrics(event_type: Freddy::CopilotConstants::STS_ACTIONS[:SUGGESTION_AVAILABLE], context_type: Freddy::CopilotConstants::CONTEXT_TYPES[:SIMILAR_INCIDENT_SUGGESTER], ticket_ids: Array(@item).map(&:display_id).join(','))
    push_copilot_to_central
  end

  def suggestions_present?
    @response_data.dig(:similar_ticket_suggestions, :resolved).present? ||
      @response_data.dig(:similar_ticket_suggestions, :unresolved).present?
  end

  def push_copilot_to_central
    Freddy::GenerativeAi::PushToCentral.new(model_properties: copilot_model_properties).call
  end

  def push_similar_ticket_suggestion(suggested_data)
    SidekiqWorker.enqueue(Ml::SimilarTicketSuggestion, suggested_data)
  end

  def validate_action_feature?
    ACTION_FEATURES.include?(params[:action])
  end

  def requires_feature_for_fetch_similar_ticket_suggestions
    render_request_error(:require_feature, 403, feature: :freddy_copilot) unless current_account.freddy_copilot_addon? || current_account.freddy_migration_enterprise_addon?
  end
  alias_method :requires_feature_for_fetch_similar_ticket_details, :requires_feature_for_fetch_similar_ticket_suggestions

  def business_agent_check
    render_request_error(:access_denied, 403) if current_user.business_agent? && Workspace.non_business_ws_ids.include?(@workspace_id)
  end

  def cache_similar_ticket_ids(resolved_ticket_ids)
    Ticket::ResolvedSimilarTicketsService.new(ticket: @item).cache_resolved_ticket_ids(resolved_ticket_ids)
  end
end
