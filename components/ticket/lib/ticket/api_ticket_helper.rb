# frozen_string_literal: true
module Ticket::ApiTicketHelper
  BULK_REPLY_PARAMS = [:ids, :reply, :workspace_id].freeze

  class << self
    def display_name(name, account_id = Account.current.id)
      name[0..(-account_id.to_s.length - 2)]
    end
  end

  private

  def archived_ticket?
    false
  end

  def get_privilege
    case params[:action]
    when 'spam_multiple', 'unspam_multiple', 'close_multiple', 'assign_multiple', 'execute_scenario', 'pick_up', 'move_workspace', 'intelligent_assign_multiple'
      :edit_ticket_properties
    when 'update_multiple'
      bulk_reply_action_only? ? :reply_ticket : :edit_ticket_properties
    when 'restore_multiple', 'delete_multiple', 'delete_forever'
      :delete_ticket
    else
      :manage_tickets
    end
  end

  def get_scoper
    case params[:action]
    when 'close_multiple', 'delete_multiple', 'restore_multiple', 'spam_multiple', 'unspam_multiple', 'assign_multiple', 'pick_up', 'update_multiple', 'move_workspace'
      scoper.includes(get_preload_associations)
    when 'delete_forever'
      archived_ticket? ? scoper : scoper.where(id: Helpdesk::SchemaLessTicket.deleted_tickets(params[:ids].split(',')).map(&:ticket_id))
    when 'unwatch_multiple'
      scoper_with_items_for_unwatch_multiple
    else
      scoper
    end
  end

  def load_objects_for(items = get_scoper, privilege = get_privilege)
    ids = params[:ids].is_a?(Array) ? params[:ids] : params[:ids].split(',').map(&:to_i)
    @items = items.scope_for_privilege(current_user, privilege).where(display_id: ids)
    @unprivileged_ids = ids - @items.map(&:display_id)
  end

  # being used for ticket list page bulk actions like close, delete, restore, etc
  def get_preload_associations
    common_includes = [
      { flexifield: :flexifield_def }, :ticket_states, :ticket_status, :requester, { schema_less_ticket: :sla_policy }, :responder, :itil_ticket,
      { group: :business_calendar }, :subscriptions, :integrated_resources, :department, :multi_select_values, :ticket_additional_data
    ]
    case params[:action]
    when 'close_multiple'
      common_includes.push(:email_config, :running_time_sheets, {itil_ticket: :requested_for_user})
    when 'delete_multiple'
      common_includes.push(:cmdb_requests)
    when 'spam_multiple'
      common_includes.push(:email_config, :cmdb_requests, {itil_ticket: :requested_for_user})
    when 'unspam_multiple'
      common_includes.push(:email_config)
    when 'pick_up', 'assign_multiple'
      common_includes.push(:email_config, {itil_ticket: :requested_for_user})
    else
      common_includes
    end
  end

  def process_item_closure(item, status_id, bulk_failed_items_hash)
    validate_business_rules(:agent, :edit_form, {status: status_id}, nil, item, false, nil, {render: false})
    item.status = status_id
    mandatory_passed = mandatory_fields_validation(item)
    business_rules_err_flag = item.errors[:business_rules].present?
    closure_rules_validation(item)
    closure_rules_err_flag = item.errors[:closure_rules].present?
    item.skip_closure_rules = true # Added to skip model validation
    if mandatory_passed && !business_rules_err_flag && !closure_rules_err_flag
      if action.eql?(:close_multiple)
        @ticket_ids << item.id if @ticket_ids
      elsif item.save
        @ticket_ids << item.id if @ticket_ids
      end
    else
      bulk_failed_items_hash = handle_close_error_messages(item, bulk_failed_items_hash, mandatory_passed, business_rules_err_flag)
    end
    bulk_failed_items_hash
  end

  def handle_close_error_messages(item, bulk_failed_items_hash, mandatory_passed, business_rules_err_flag)
    if item.errors[:closure_rules].present?
      handle_closure_rule_errors(bulk_failed_items_hash, item)
    elsif !mandatory_passed
      bulk_failed_items_hash[:mandatory_field_missing][:ids] << item.display_id
    elsif business_rules_err_flag
      handle_business_rule_errors(bulk_failed_items_hash, item)
    end
    bulk_failed_items_hash
  end

  def handle_business_rule_errors(bulk_failed_items_hash, item)
    bulk_failed_items_hash[:violated_business_rules][:ids] << item.display_id
    bulk_failed_items_hash[:violated_business_rules][:description] += item.errors[:business_rules] if bulk_failed_items_hash[:violated_closure_rules].key?(:description)
    bulk_failed_items_hash
  end

  def handle_closure_rule_errors(bulk_failed_items_hash, item)
    bulk_failed_items_hash[:violated_closure_rules][:ids] << item.display_id
    bulk_failed_items_hash[:violated_closure_rules][:description].merge!(item.errors[:closure_rules].reduce { |cumulative_hash, h| (cumulative_hash || {}).merge(h) }) if bulk_failed_items_hash[:violated_closure_rules].key?(:description) and !item.errors[:closure_rules].nil? and item.errors[:closure_rules].size > 0
    bulk_failed_items_hash
  end

  def render_bulk_action_response
    failed_count = @unprivileged_ids.size + (@failed_ids&.size || 0)
    if failed_count.zero?
      head :no_content
    else
      total_count = params[:ids].is_a?(Array) ? params[:ids].size : params[:ids].split(',').size
      @response_data = {
          success: 'partial',
          total_count: total_count,
          success_count: total_count - failed_count,
          failed_count: failed_count
      }
      @response_data.merge!(BulkTicketFailureResponse.get_bulk_error_response(
          BulkTicketFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids, failed_ids: @failed_ids })))
      render '/response', status: :multi_status
    end
  end

  def bulk_reply_action_only?
    params[cname].except(*BULK_REPLY_PARAMS).blank? && params[cname].dig(:reply, :body).present?
  end

  def fetch_association_fields
    api_assocition_all_fields = {}
    api_assocition_all_fields.merge!(Ticket::ApiTicketConstants::TICKET_ASSOCIATION_SERVICE_ITEM_FIELDS) if Account.current.features_included?(FeatureConstants::SERVICE_CATALOG)
    api_assocition_all_fields.merge!(Ticket::ApiTicketConstants::TICKET_ASSOCIATION_FIELDS)
    api_assocition_all_fields.merge!(WorkspaceStrategies::Helpers::Ticket.fetch('workspace_association_fields'))
    api_assocition_all_fields
  end

  def fetch_association_asset_fields
    Ticket::ApiTicketConstants::TICKET_ASSOCIATION_ASSETS_FIELDS
  end

  def fetch_association_inventory_and_services_fields
    Ticket::ApiTicketConstants::TICKET_ASSOCIATION_INVENTORY_AND_SERVICES_FIELDS
  end

  def associated_asset_field_type
    'associated_asset_types'
  end

  def impacted_service_field_type
    'impacted_services_types'
  end

  def requester_department_field_type
    'requester_department_ids'
  end
end
