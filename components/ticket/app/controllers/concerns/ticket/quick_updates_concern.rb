# frozen_string_literal: true
module Ticket::QuickUpdatesConcern extend ActiveSupport::Concern
  include TicketFieldsValidation
  include ItilFieldsValidation
  include ClosureRulesUtil

  included do
    before_action :validate_quick_update_params, :sanitize_quick_update_params, only: [:quick_assign, :quick_action]
    before_action :validate_fetch_drop_down_params, only: [:fetch_drop_down_values]
  end

  # TODO - Can be removed once we move TPCR to ember
  def quick_assign
    flag = quick_assign_helper
    unless flag
      if @quick_action_falied
        change_lifecycle_rules_error? ? render_change_lifecycle_errors : render_errors(@item.errors)
        return
      end
      error_handling(@quick_assign_status_error)
    end
    render '/response'
  end

  def quick_action
    return if Account.current.msp_client_acl? && !validate_quick_action_values
    if quick_assign_helper
      @response_data = set_quick_action_success_response
      status = :ok
    else
      if @quick_action_falied
        change_lifecycle_rules_error? ? render_change_lifecycle_errors : render_errors(@item.errors)
        return
      end
      error_handling(@quick_assign_status_error)
      status = :bad_request
    end
    render '/response', status: status
  end

  def fetch_drop_down_values
    begin
      @response_data = safe_send("fetch_#{params[:assign]}_values")
    rescue => e
      @response_data = {}
    end
    render "/response"
  end

  def fetch_all_ws_status
    statuses = Account.current.ticket_status_values_from_cache.collect { |status| { id: status.status_id, value: status.name, stop_sla_timer: status.stop_sla_timer } }
    status_field = Account.current.memoized_all_ticket_fields_by_name['status']
    mappings = User.current.user_workspaces_exclude_global(:manage_tickets).each_with_object({}) do |workspace, hsh|
      hsh[workspace.display_id] = status_field.enabled_choice_ids(workspace)
    end
    @response_data = {statuses: statuses, meta: { ws_choice_mapping: mappings } }
    render "/response"
  end

  def set_failed_response(scoped_items)
    if params[:bulk_failed_items_hash]
      @failed_item_hash = []
      bulk_failed_items_hash = params[:bulk_failed_items_hash]
      bulk_failed_items_hash.each do |error_name,item_ids|
        status = (cname == "ticket") ? :ticket_status : :itil_status
        failed_items = safe_send("fetch_failed_items", JSON.parse(item_ids), scoped_items,status)
        if failed_items.present?
          failed_items = blue_print.render_as_hash(failed_items, view: :table_ui_skeleton,select_fields: @selected_columns.keys) 
          @failed_item_hash.push({ error_message: I18n.t("js_translations.error_heading.#{error_name}"), failed_items: failed_items })
        end
      end
    end
    @response_data[:failed_item_hash] = @failed_item_hash
  end

 private
   def fetch_agent_group_values
       data={}
       user_groups_id = current_user.groups.pluck(:id)
       data[:groups] = current_account.groups_from_cache.collect {|gp|
        {id: gp.id, name: CGI.unescapeHTML(gp.name), my_group: user_groups_id.include?(gp.id), workspace_id: gp.workspace_id} }.sort_by { |gp| [(user_groups_id.include?(gp[:id]) ? 0 : 1), gp[:name].downcase] }
       data[:agents] = current_account.agents_from_cache.collect { |au| {id: au.user_id, name: au.name, workspace_ids: au.user.try(:workspace_ids) } }
       data[:group_agents] = fetch_group_values
       data
    end

  def fetch_group_values
    return if params[:value].blank?
    current_account.agent_groups.joins(:user).
      where(group_id: params[:value],observer: false).order('users.name,users.string_uc02').
      select("coalesce(concat(users.name,' ',users.string_uc02), users.name) as name, users.id, workspace_id").
      collect { |au| {id: au.id, name: au.name, workspace_id: au.workspace_id} }
  end

  def validate_fetch_drop_down_params
    params[:value] = params[:value]&.to_i
    fetch_drop_down_validation = Ticket::TicketQuickUpdateValidation.new(params)
    api_error_handling(fetch_drop_down_validation.errors.full_messages.flatten) unless fetch_drop_down_validation.valid?
  end

  def quick_assign_helper
    flag = true
    begin
      field_value = params[cname][:value]
      if params[cname][:assign].eql?('agent_group')
        agent_group_assignment(field_value)
      else
        flag = status_assignment(field_value, flag)
        @item.public_send("#{params[cname][:assign]}=" ,  params[cname][:value]) if flag
      end
      if flag && @item.changed?
        unless @item.save
          @quick_action_falied = true
          return false
        end
      end
    end
    @response_data = { success: flag }
    flag
  end

  def agent_group_assignment(field_value)
    sub_field_value = params[cname][:sub_value]
    @item.group_id = field_value
    if cname.eql?('ticket')
      @item.responder_id = sub_field_value
    else
      @item.owner_id = sub_field_value
    end
  end

  def status_assignment(field_value, flag)
    return flag unless params[cname][:assign].eql?('status')
    @quick_assign_status_error = []
    if cname == 'ticket'
      @item.status = field_value
      flag = mandatory_fields_validation(@item)
      @quick_assign_status_error << :mandatory_fields unless flag
    end
    if resolved_statuses.include?(field_value)
      if cname.in?(%w[change problem release])
        flag = mandatory_fields_validation_for_closure
        @quick_assign_status_error << :mandatory_fields unless flag
      end
      flag = check_closure_rule_validation(field_value, flag) unless cname.in?(%w[change release])
    end
    flag
  end

  def check_closure_rule_validation(field_value, flag)
    @item.status = field_value
    closure_rules_validation(@item)
    closure_rules_flag = @item.errors.blank?
    flag = closure_rules_flag && flag
    @item.skip_closure_rules = true if flag
    flag
  end

  def validate_quick_action_values
    user_id = params[cname][:sub_value]
    return true unless user_id

    agent = current_account.agents_from_cache.find { |a| a.user_id == user_id }
    workspace_id = @item.workspace_id
    return true if WorkspaceStrategies::Helpers::User.fetch(:workspace_access, agent.user, workspace_id)

    render_errors({ responder_id: :user_not_in_workspace }, { workspace_id: workspace_id })
    false
  end

  def validate_quick_update_params
    additional_fields = quick_action? ? [:include] : []
    params[cname].permit(:id, :assign, :value, :sub_value, *additional_fields)
    params[cname][:value] = params[cname][:value].to_i
    params[cname][:sub_value] = params[cname][:sub_value].to_i
    quick_update_validation = quick_update_validation_class.new(params[cname], @item)
    if quick_action?
      render_errors(quick_update_validation.errors, quick_update_validation.error_options ) unless quick_update_validation.valid?
    # TODO - Remove this else block later
    else
      api_error_handling(quick_update_validation.errors.full_messages.flatten) unless quick_update_validation.valid?
    end
  end

  def sanitize_quick_update_params
    quick_update_delegator = quick_update_delegator_class.new(params[cname], cname)
    if quick_action?
      render_errors(quick_update_delegator.errors, {} ) unless quick_update_delegator.valid?
    # TODO - Remove this else block later
    else
      api_error_handling(quick_update_delegator.errors.messages.values.flatten) unless quick_update_delegator.valid?
    end
    params[:include] = params[:include].split(',').map!(&:strip) if params[:include]
    params[cname][:value] = nil if params[cname][:value] == 0
    params[cname][:sub_value] = nil if params[cname][:sub_value] == 0
  end

  def api_error_handling(err)
    @response_data = { success:false }
    @response_data[:failed_flash] = err
    render "/response"
  end

  def set_quick_action_success_response
    # no - op
    # to be overridden in child controllers
  end

  def resolved_statuses
    # to be overridden in child controllers
    ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES
  end

  def quick_update_validation_class
    # to be overridden in child controllers
    ::Ticket::TicketQuickUpdateValidation
  end

  def quick_update_delegator_class
    # to be overridden in child controllers
    ::Ticket::TicketQuickUpdateDelegator
  end

  def error_handling(err)
    return unless params[cname][:assign].eql?('status')
    return if non_closure_ticket_mandatory_fields_error_update?(err)
    closure_error_update(err)
  end

  def non_closure_ticket_mandatory_fields_error_update?(err)
    if quick_action? && cname == 'ticket' && !resolved_statuses.include?(params[cname][:value]) && err.include?(:mandatory_fields)
      @response_data.merge!(ErrorHelper.construct_error_message_for_private_api(:mandatory_field_missing, '', [{ mandatory_fields: I18n.t('closure_rules.ticket_errors.mandatory_fields')}]))
      true
    else
      false
    end
  end

  def closure_error_update(err)
    @item.errors.add(:closure_rules, message: { mandatory_fields: I18n.t('closure_rules.ticket_errors.mandatory_fields') }) if err.include?(:mandatory_fields)
    if quick_action?
      @response_data.merge!(construct_closure_rules_error(@item, :private_api_errors))
    else
      failed_flash = construct_closure_rules_error(@item, :toastr_without_links)
      @response_data[:failed_flash] = failed_flash
    end
  end

  def quick_action?
    current_action?('quick_action')
  end
end
