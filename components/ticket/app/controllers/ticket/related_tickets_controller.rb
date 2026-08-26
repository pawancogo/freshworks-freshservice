# frozen_string_literal: true
class Ticket::RelatedTicketsController < Ticket::ApplicationController
  include Ticket::TicketConcern
  include Itil::RelatedTicketsSearch
  include BusinessRules::ExecControllerMethods
  include BusinessRules::ModelHelper
  include ArchivalConcern
  include Ticket::ApiTicketHelper
  include Helpdesk::Utils::LocaleMethods
  include Freddy::FreddyCopilotMetricsConcern

  before_action :validate_filter_params, only: [:fetch_child_tickets]
  before_action :validate_params, :load_object
  before_action :check_privilege
  before_action :load_related_tickets_to_associate, only: [:associate_child_tickets]
  before_action :delegator_validation
  before_action :validate_parent_business_rules, only: [:associate_child_tickets]
  before_action :api_set_locale, only: [:fetch_child_tickets, :fetch_parent_ticket, :suggest_child_tickets, :suggest_parent_tickets]
  around_replica_for(actions: %i[fetch_child_tickets suggest_child_tickets fetch_parent_ticket  suggest_parent_tickets])

  def validate_parent_business_rules
    return unless @item && current_account.business_rules_enabled? && current_account.br_system_action_enabled?
    render_custom_errors and return if br_action_resticted?(@item, BusinessRules::Constants::ADD_CHILD_TICKET)
  end

  def fetch_child_tickets
    preload_options = [:requester, :ticket_status]
    preload_options.push(:ticket_states, successor_tickets_mappings: [predecessor_ticket: [:ticket_status]]) if !params['type'].eql?('archived')
    query = filter_query(params['query_hash']) if params['query_hash'].present?
    order_type = params['order_type'] || :desc
    related_tickets = scoper.where(Hash(query)).preload(preload_options).merge(Helpdesk::MajorMinorTicket.order(id: order_type))
    render_view(blueprint, paginate_items(related_tickets), 200, {view: :related_tickets_view, root: :child_tickets})
  end

  def fetch_parent_ticket
    parent_ticket = @item.major_ticket || @item.major_archived_ticket
    render_view(blueprint, parent_ticket, 200, {view: :related_tickets_view, root: :parent_ticket})
  end

  # based on UI components, response data may be expected from associate & remove endpoints
  def associate_child_tickets
    errors = []
    @assoc_tickets.each do |assoc_ticket|
      association = @item.minor_tickets_association.build(minor_ticket_id: assoc_ticket.id)
      errors << assoc_ticket.display_id unless association.save
    end
    event_type = Freddy::CopilotConstants::STS_ACTIONS[:ASSOCIATE_CHILD_TICKETS]
    context_type = Freddy::CopilotConstants::CONTEXT_TYPES[:SIMILAR_INCIDENT_SUGGESTER]
    log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @item.display_id)
    send_copilot_analytics(action: event_type, context_type: context_type)
    failed_tickets = BulkTicketFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids, failed_ids: @failed_ticket_ids })
    render_associate_child_tickets_respone(failed_tickets)
  end

  def associate_parent_ticket
    parent_ticket = @item.association(:major_tickets_association).build(major_ticket_id: @assoc_ticket.id)
    parent_ticket.association_direction = :parent_added_to_child

    if parent_ticket.save
      render_data({ success: true }, status: :ok)
    else
      render_errors(parent_ticket.errors)
    end
  end

  def remove_minor_ticket
    render_custom_errors and return unless @item.minor_tickets_association.find_by(minor_ticket_id: @assoc_ticket.id).try(:destroy)
    head 204
  end

  def remove_major_ticket
    render_custom_errors and return unless @item.major_tickets_association.try(:destroy)
    head 204
  end

  def suggest_child_tickets
    suggested_tickets = search_related_tickets(@item, params[:search_term])
    render_view(blueprint, suggested_tickets, 200, {view: :related_tickets_view, root: :search_results})
  end

  def suggest_parent_tickets
    suggested_tickets = search_related_parent_tickets(@item, params[:search_term])
    render_view(blueprint, suggested_tickets, 200, {view: :related_tickets_view, root: :search_results})
  end

  def validate_filter_params
    super(%w(type query_hash))
  end

  private

  def scoper
    params['type'].eql?('archived') ? @item.minor_archived_tickets.exclude_archived_ws : @item.minor_tickets.exclude_archived_ws
  end

  def filter_query(query_hash)
    query = Hash[JSON.parse(query_hash).map { |obj| [obj['condition'], obj['value']] }]
    query['workspace_id'] = query['workspace_id'].first['id'].to_s if Account.current.msp_ws_multi_select? && query['workspace_id'].is_a?(Array) && query['workspace_id'].first.is_a?(Hash)
    query.delete('workspace_id') if query['workspace_id'].to_i.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    query['responder_id'] = responder_filter(query['responder_id'])if query['responder_id'].present?
    query['status'] = status_filter(query['status']) if query['status'].present?
    query
  end

  def responder_filter(responder_hash)
    responder_hash.map! do |id|
      id = id.to_i
      next nil if id == TicketConstants::FILTER_UNASSIGNED_AGENT
      next current_user.id if id == TicketConstants::FILTER_ME_AGENT
      id
    end
  end

  def status_filter(status_hash)
    status_hash.map! do |status|
      (status.to_i == TicketConstants::FILTER_UNRESOLVED_STATUS) ? Helpdesk::TicketStatus.unresolved_statuses(current_account) : status
    end
  end

    def nscname
      "related_ticket"
    end

  def validate_params
    validation = Ticket::RelatedTicketValidation.new(params, nil, true)
    render_errors(validation.errors, validation.error_options) unless validation.valid?
  end

  def load_object
    @item = current_account.tickets.find_by(display_id: params[:id]) || fetch_archived_entity(params[:id], true)
    log_and_render_404 and return unless @item

    if action_name == 'fetch_child_tickets'
      # Onboarding and Offboarding supervisors or initiators needn't to have ticket permission to see the list of child tickets.
      (onboarding_permission? && @item.onboarding_ticket?) || (offboarding_permission? && @item.offboarding_ticket?) || verify_ticket_permission
    else
      verify_ticket_permission
    end
  end

  def onboarding_permission?
    current_account.features_included?(:employee_onboarding) && (current_user&.user_workspaces(:view_all_onboarding_requests).present? || current_user&.onboarding_user?)
  end

  def offboarding_permission?
    current_account.features_included?(:offboarding) && (current_user&.user_workspaces(:view_all_offboarding_requests).present? || current_user&.offboarding_user?)
  end

  def load_related_tickets_to_associate
    @total_count = params['ticket_ids'].size
    items = current_account.tickets.where(display_id: params['ticket_ids']).scope_for_privilege(current_user, :edit_ticket_properties)
    @unprivileged_ids = params['ticket_ids'] - items.map(&:display_id)
    params['ticket_ids'].delete_if { |id| @unprivileged_ids.include?(id) }
  end

  def load_archive_supported_actions
    [:fetch_child_tickets, :fetch_parent_ticket]
  end

  def delegator_validation
    delegator = Ticket::RelatedTicketDelegator.new(@item, params)
    render_custom_errors(delegator, true) unless delegator.valid?
    @assoc_ticket = delegator.assoc_ticket if delegator.assoc_ticket.present?
    @assoc_tickets = delegator.assoc_tickets.compact if delegator.assoc_tickets.present?
    @failed_ticket_ids = delegator.failed_tickets if delegator.failed_tickets.present?
  end

  def render_associate_child_tickets_respone(failed_tickets)
    failed_count = @total_count - Array(@assoc_tickets).size
    @response_data = if failed_count == 0
      {
        success: true,
        status: 200
      }
    else
      {
        success: 'partial',
        total_count: @total_count,
        success_count: @total_count - failed_count,
        failed_count: failed_count,
        status: 207
      }
    end
    @response_data.merge!(BulkTicketFailureResponse.get_bulk_error_response(failed_tickets)) if failed_count > 0
    render '/response', status: @response_data.delete(:status)
  end

  def feature_name
    :related_tickets
  end

  def blueprint
    ::Ticket::TicketBlueprint
  end

  def send_copilot_analytics(action:, context_type:)
    return unless current_user.copilot_abilities_role?
    Freddy::CopilotReportsGenerate.new(params: {
      action: action,
      context_type: context_type,
      ticket_id: @item.display_id,
      user_id: current_user.id
    }).call
  end

  def validatable_workspace_id
    @item.workspace_id
  end
end
