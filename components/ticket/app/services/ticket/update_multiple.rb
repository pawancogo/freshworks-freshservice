# frozen_string_literal: true
class Ticket::UpdateMultiple < ApplicationService
  include TicketFieldsValidation
  include ClosureRulesUtil
  include BusinessRules::ExecControllerMethods

  attr_reader :params, :ticket_params, :failed_tickets, :unprivileged_ids

  def initialize(params, items, options = {})
    @items = items
    @params = params
    @ticket_params = params.except(:ids, :tags, :reply)
    @unprivileged_ids = options[:unprivileged_ids]
    @bulk_reply = options[:bulk_reply]
    @failed_tickets = BulkTicketFailureResponse.get_failed_items_hash(:update_multiple, { unprivileged_ids: @unprivileged_ids })
  end

  def call
    @items.each { |item| process_ticket_update(item) } if ticket_params.present?
    failed_tkt_array = failed_tickets.flat_map { |_k, v| v[:ids].to_a }.uniq
    valid_ids = @items.map(&:display_id) - failed_tkt_array
    enqueue_worker(valid_ids) if valid_ids.present?
    success_response(failed_tkt_array.size)
  end

  private

  def success_response(failed_count)
    total_count = params[:ids].size
    if failed_count == 0
      {
        success: true,
        status: 200
      }
    else
      response = {
        success: 'partial',
        total_count: total_count,
        success_count: total_count - failed_count,
        failed_count: failed_count,
        status: 207
      }
      response.merge!(BulkTicketFailureResponse.get_bulk_error_response(failed_tickets))
    end
  end

  def enqueue_worker(ids)
    SidekiqWorker.enqueue(
      Ticket::BulkTicketActions,
      ticket_ids: ids,
      ticket_params: ticket_params,
      tags: params[:tags],
      reply_params: params[:reply],
      bulk_reply: @bulk_reply,
      disable_notification: false,
      action: :update_multiple
    )
  end

  def process_ticket_update(ticket)
    # business rules take precedence over mandatory validations
    validate_business_rules(:agent, :edit_form, ticket_params, nil, ticket, false, nil, { render: false })
    ticket_params.each { |key, value| ticket.send("#{key}=", value) }

    flag = mandatory_fields_validation(ticket)
    business_rules_err_flag = ticket.errors[:business_rules].present? if flag
    closure_rules_validation(ticket) if flag
    closure_rules_flag = ticket.errors[:closure_rules].present?
    validate_with_delegator(ticket) if flag

    record_ticket_validation_failure(ticket, flag, business_rules_err_flag, closure_rules_flag)
  end

  def record_ticket_validation_failure(ticket, flag, business_rules_err_flag, closure_rules_flag)
    if !flag
      record_failure(:mandatory_field_missing, ticket)
    elsif business_rules_err_flag
      record_failure(:violated_business_rules, ticket)
    elsif closure_rules_flag
      record_failure(:violated_closure_rules, ticket)
    elsif ticket_params[:group_id] || ticket_params[:responder_id]
      record_agent_group_failures(ticket)
    end
  end

  def record_agent_group_failures(ticket)
    # validate agent-group combination only if either group or agent is updated
    record_invalid_responder_failure(ticket)
    update_failed_tickets = workspace_failure_bucket
    update_failed_tickets << ticket.display_id if ticket.responder_id && ticket.group_id && !valid_agent_group_combination?(ticket)
    update_failed_tickets << ticket.display_id if ticket_params[:responder_id].present? && workspace_privileges_violated?(ticket, ticket_params[:responder_id])
  end

  def record_invalid_responder_failure(ticket)
    return unless ticket_params[:responder_id].present? && invalid_responder?(ticket, ticket_params[:responder_id])

    failed_tickets[:violated_business_agent_ws][:ids] << ticket.display_id
  end

  def workspace_failure_bucket
    Account.current.multi_workspace_mode? ? failed_tickets[:workspace_configurations_violated][:ids] : failed_tickets[:violated_agent_groups_items][:ids]
  end

  def validate_with_delegator(ticket)
    ticket_fields = ticket_workspace_context(ticket).active_ticket_fields_from_cache.reject { |x| x.field_type.eql?('custom_content') }
    delegator = build_bulk_update_delegator(ticket, ticket_fields)
    return true if delegator.valid?

    has_department_error, has_custom_field_error = classify_delegator_errors(delegator, ticket, ticket_fields)
    record_delegator_failures(ticket, has_department_error, has_custom_field_error)
    log_delegator_failure(ticket, delegator)
    !(has_department_error || has_custom_field_error)
  end

  def record_delegator_failures(ticket, has_department_error, has_custom_field_error)
    failed_tickets[:violated_department_client][:ids] << ticket.display_id if has_department_error
    failed_tickets[:violated_custom_field_client][:ids] << ticket.display_id if has_custom_field_error
  end

  def log_delegator_failure(ticket, delegator)
    Rails.logger.error("Ticket::UpdateMultiple :: Account: #{ticket.account_id} : Delegator validation failed for ticket #{ticket.display_id}: #{delegator.errors.full_messages.join(', ')}")
  end

  def build_bulk_update_delegator(ticket, ticket_fields)
    options = {
      ticket_fields: ticket_fields,
      custom_fields: params['custom_field'],
      current_context: ticket_workspace_context(ticket),
      validation_context: :update_multiple
    }
    ::Ticket::BulkTicketUpdateDelegator.new(ticket, options)
  end

  def classify_delegator_errors(delegator, ticket, ticket_fields)
    has_department_error = false
    has_custom_field_error = false
    delegator.errors.each do |error|
      if error.attribute == :department_id
        has_department_error = true
      else
        has_custom_field_error = true
        record_custom_field_violation(error, ticket, ticket_fields)
      end
    end
    [has_department_error, has_custom_field_error]
  end

  def record_custom_field_violation(error, ticket, ticket_fields)
    error_field = ticket_fields.find { |f| f.name == error.attribute.to_s }
    violations = failed_tickets[:violated_custom_field_client][:description]
    violations[error_field.id] ||= Set.new
    violations[error_field.id] << ticket.display_id
  end

  def record_failure(key, ticket)
    failed_tickets[key][:ids] << ticket.display_id
  end

  def ticket_workspace_context(ticket)
    Account.current.workspaces_from_cache_by_display_ids.fetch(ticket.workspace_id, Account.current.workspaces_from_cache_by_display_ids[Workspace::PRIMARY_WORKSPACE_DISPLAY_ID])
  end
end
