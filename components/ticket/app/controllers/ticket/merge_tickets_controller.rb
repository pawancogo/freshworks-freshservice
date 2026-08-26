# frozen_string_literal: true
class Ticket::MergeTicketsController < Ticket::ApplicationController
  include Ticket::MergeTicketActions
  include Freddy::FreddyCopilotMetricsConcern

  skip_before_action :load_object
  before_action :validate_params, :sanitize_params
  before_action :set_source_params, :set_target_params, only: :complete_merge, unless: :private_api?

  def merge
    @response_data = { target: { ticket_id: @target_ticket.display_id },
      source: { ticket_ids: @source_tickets.map(&:display_id) }
    }
    render '/response'
  end

  def complete_merge
    handle_merge
    event_type = Freddy::CopilotConstants::STS_ACTIONS[:MERGE_TICKETS]
    context_type = Freddy::CopilotConstants::CONTEXT_TYPES[:SIMILAR_INCIDENT_SUGGESTER]
    log_copilot_metrics(event_type: event_type, context_type: context_type, ticket_ids: @target_ticket.display_id)
    send_copilot_analytics(action: event_type, context_type: context_type)
    render_success
  end

  private
  
    def nscname
      "merge_ticket"
    end

  def scoper
    current_account.tickets.visible.scope_for_privilege(current_user, :merge_or_split_ticket)
  end

  def archival_scoper
    current_account.archived_tickets
  end

  def load_target_ticket
    @target_ticket = scoper.find_by(display_id: params[:target][:ticket_id])
  end

  def load_source_tickets
    @source_tickets = scoper.includes([:ticket_states, :requester]).where(display_id: params[:source][:ticket_ids]).order('status, created_at DESC')
  end

  def validate_params
    permit_arr = []
    if params[:target].is_a? String
      permit_arr << :target
    else
      permit_arr << {target: {}}
    end

    if params[:source].is_a? String
      permit_arr << :source
    else
      permit_arr << {source: {}}
    end
    params[cname] = params[cname].permit(permit_arr)
    merge_tickets_validation = Ticket::MergeTicketsValidation.new(params[cname])
    render_custom_errors(merge_tickets_validation, true) unless merge_tickets_validation.valid?(action)
  end

  def sanitize_params
    load_source_tickets
    load_target_ticket
    # Merge ticket functionality is not supported for archived tickets
    render_request_error(:cant_perform_action_on_archived_ticket, 403) and return if !private_api? && include_archived_tickets?
    merge_ticket_delegator = Ticket::MergeTicketsDelegator.new(params[cname], @source_tickets, @target_ticket)
    render_custom_errors(merge_ticket_delegator, true) unless merge_ticket_delegator.valid?
  end

  def set_target_params
    ticket_links = []
    @source_tickets.map do |t|
      portal = current_portal || t.portal
      ticket_links << "<a href='#{portal.url_protocol}://#{portal.host}/helpdesk/tickets/#{t.display_id}' target='_blank' class='merge_links'>#{t.display_id}</a>"
    end

    params[:target][:note] =  construct_target_note(@source_tickets, @target_ticket, ticket_links)
    params[:target][:is_private] = true
  end

  def set_source_params
    params[:source][:note] = I18n.t('helpdesk.merge.confirm_merge.source_merge_description', ticket_id: @target_ticket.display_id,
            full_domain: current_portal&.portal_url || @target_ticket.portal.host )
    params[:source][:is_private] = true
  end

  def render_success
    if private_api?
      @response_data = { count: @source_tickets.length, target: { ticket_id: @target_ticket.display_id }, source: { ticket_ids: @source_tickets.map(&:display_id) } }
    else
      @response_data = { status: I18n.t('helpdesk.merge.confirm_merge.success', count: @source_tickets.length, target_ticket_id: @target_ticket.display_id,
              source_tickets: @source_tickets.map(&:display_id).to_sentence) }
    end
    render '/response', status: :ok
  end

  def construct_target_note(source, target, ticket_ids)
    "#{I18n.t('helpdesk.merge.bulk_merge.target_note_description1', count: source.length)} #{ticket_ids.to_sentence} #{I18n.t('helpdesk.merge.bulk_merge.target_note_description2', count: source.length, ticket_id: target.display_id)}"
  end

  def current_portal
    (Portal.current && !Portal.current.main_portal) ? Portal.current : nil
  end

  def include_archived_tickets?
    return false unless current_account.ticket_archival?
    return true if @target_ticket.nil? && archival_scoper.find_by(display_id: params[:target][:ticket_id])
    invalid_ticket_ids = params[cname].dig(:source, :ticket_ids) - @source_tickets.map(&:display_id)
    return true if invalid_ticket_ids.present? && archival_scoper.where(display_id: invalid_ticket_ids).present?
    false
  end

  def send_copilot_analytics(action:, context_type:)
    return unless current_user.copilot_abilities_role?
    Freddy::CopilotReportsGenerate.new(params: {
      action: action,
      context_type: context_type,
      ticket_id: @target_ticket.display_id,
      user_id: current_user.id
    }).call
  end
end
