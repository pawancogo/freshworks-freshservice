# frozen_string_literal: true
module Helpdesk::TicketFilterConcern
  extend ActiveSupport::Concern
  include Search::TicketSearch
  include ::Ticket::TicketField::TicketStatus
  include WorkspaceMultiselectFilterAccessibleHelper

  # TODO: This concern can be included in custom_ticket_filter.rb model to avoid duplicate code. Currently only being used for Ticket Boards.

  included do
    attr_accessor :query_hash
    after_create :create_accessible
    after_update :save_accessible
    after_commit :clear_cache_on_create_and_delete, on: [:create, :destroy]
    after_commit :clear_cache, on: :update
  end

  MODEL_NAME = 'Helpdesk::Ticket'

  # Required when we include this concern in custom_ticket_filter.rb model
  # def permission?(user)
  #   (accessible.all_agents?) or (accessible.only_me? and accessible.user_id == user.id) or (accessible.group_agents? and !user.agent_groups.find_by(group_id: accessible.group_id).nil?)
  # end

  def definition
    @definition ||= begin
      defs = {}
      default_fields_definition(defs)
      default_category_and_custom_dropdown_definition(defs)
      default_value_definitions(defs)
      defs
    end
  end

  def default_fields_definition(defs)
    TicketConstants::DEFAULT_COLUMNS_KEYS_BY_TOKEN.each do |name, cont|
      defs[name.to_sym] = { get_op_list(cont).to_sym => cont  , :name => name, :container => cont,
      :operator => get_op_list(cont) }
    end
  end

  def default_category_and_custom_dropdown_definition(defs)
    category_cond = "OR helpdesk_ticket_fields.field_type = 'default_category'" if Account.current.features_included?(:default_category)
    cond = "((flexifield_def_entry_id is not NULL AND field_type in ('custom_dropdown', 'nested_field')) #{category_cond}) AND helpdesk_ticket_fields.parent_id IS NULL AND helpdesk_ticket_fields.deleted = 0"
    Helpdesk::TicketField.where(cond).includes(:nested_ticket_fields).each do |col|
      defs[get_id_from_field(col).to_sym] = { get_op_from_field(col).to_sym => get_container_from_field(col), name: col.label, container: get_container_from_field(col), operator: get_op_from_field(col) }
      col.nested_ticket_fields.each do |nested_col|
        defs[get_id_from_field(nested_col).to_sym] = { get_op_list('dropdown').to_sym => 'dropdown', name: nested_col.label, container: 'dropdown', operator: get_op_list('dropdown') }
      end if col.nested_field? || col.category_field?
    end
  end

  # Some hack for default values
  def default_value_definitions(defs)
    defs['helpdesk_subscriptions.user_id'.to_sym] = ({operator: :is_in, is_in: :dropdown, options: [], name: 'helpdesk_subscriptions.user_id', container: :dropdown})
    defs[:spam] = ({operator: :is, is: :boolean, options: [], name: :spam, container: :boolean})
    defs[:deleted] = ({operator: :is, is: :boolean, options: [], name: :deleted, container: :boolean})
    defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.trashed_column}"] = ({operator: :is, is: :boolean, options: [], name: :trashed, container: :boolean})
    defs[:requester_id] = ({operator: :is_in, is_in: :dropdown, options: [], name: :requester_id, container: :dropdown})  # Added for email based custom view, which will be used in integrations.
    defs[:"helpdesk_tickets.id"] = ({operator: :is_in, is_in: :dropdown, options: [], name: 'helpdesk_tickets.id', container: :dropdown})
    defs[:"helpdesk_ticket_states.resolved_at"] = ({operator: :is_greater_than, is_in: :resolved_at, options: [], name: 'helpdesk_ticket_states.resolved_at', container: :resolved_at})
    defs[:"itil_approvals.member_id = %s or itil_approvals.delegatee_id = %s"] = ({operator: :is_in, is_in: :custom_condition, options: [], name: '', container: :custom_condition})
    defs[:"itil_approvals.approval_status"] = ({operator: :is_in, is_in: :dropdown, options: [], name: 'itil_approvals.approval_status', container: :dropdown})
    defs[:"helpdesk_schema_less_tickets.#{Helpdesk::SchemaLessTicket.ml_tfs_attributes}"] = ({operator: :contains, contains: :text, options: [], name: '', container: :text})
  end

  def deserialize_from_params(params)
    set_variables_from_params(params)
    add_conditions_from_hash(params)
    validate! if params[:wf_submitted].eql?('true')
    self
  end

  def set_variables_from_params(params)
    [:filter, :page, :order].each { |var_type| send("set_#{var_type}_variables".to_sym, params) }
    set_self_attributes(params)
  end

  def set_filter_variables(params)
    @conditions               = []
    @match                    = :and
    @key                      = params[:wf_key] || id.to_s
    @filter_fields_to_select  = params[:select_fields] if params[:select_fields]
    @html_format              = params[:html_format] || false
    @select_only              = params[:select_only]
    @raw_tickets              = params[:raw_tickets]
    @preload_associations     = params[:preload_association]
  end

  def set_page_variables(params)
    @per_page                 = params[:wf_per_page] || default_per_page
    @page                     = params[:page] || 1
    @without_pagination       = params[:without_pagination] if params[:without_pagination]
    @using_pagy = params[:pagy] || false
  end

  def set_order_variables(params)
    @order_type               = ::Ticket::TicketsFilter::SORT_ORDER_FIELDS.map { |x| x[0].to_s }.include?(params[:wf_order_type]) ? params[:wf_order_type] : default_order_type
    @order                    = ::Ticket::TicketsFilter.sort_fields_options.map { |x| x[1].to_s }.include?(params[:wf_order]) ? params[:wf_order] : default_order
    @group_by                 = params[:group_by]
  end

  def set_self_attributes(params)
    self.model_class_name     = params[:wf_model] if params[:wf_model]
    # Is setting ID here valid?
    self.id                   = params[:wf_id].to_i unless params[:wf_id].blank?
    self.name                 = params[:filter_name].to_s.strip unless params[:filter_name].blank?
  end

  # We might need this when using this concern for custom_ticket_filter.rb
  # def set_export_variables(params)
  #   @fields = []
  #   params[:wf_export_fields].split(',').each do |fld|
  #     @fields << fld.to_sym
  #   end if params[:wf_export_fields].present?
  #   @format = params[:wf_export_format].blank? ? :html : params[:wf_export_format].to_sym
  # end

  def add_conditions_from_hash(params)
    action_hash = get_action_hash(params)
    self.query_hash = action_hash

    action_hash.each do |filter|
      add_condition(filter['condition'], filter['operator'].to_sym, filter['value']) unless filter['value'].nil?
    end

    add_requester_conditions(params)
    add_tag_filter(params)
  end

  def get_action_hash(params)
    # return default_filter(params[:filter_name], !!params[:export_fields]) if params[:data_hash].blank?
    return data[:data_hash] unless params.key?(:data_hash)
    action_hash = params[:data_hash]
    action_hash = ActiveSupport::JSON.decode params[:data_hash] if !params[:data_hash].kind_of?(Array)
    #### Very bad condition need to change -- error prone
    if !params[:filter_name].eql?('spam') and !params[:filter_name].eql?('deleted')
      action_hash.push({ 'condition' => 'spam', 'operator' => 'is', 'value' => false})
      action_hash.push({ 'condition' => 'deleted', 'operator' => 'is', 'value' => false})
    end
    action_hash
  end


  def add_requester_conditions(params)
    add_condition('requester_id', :is_in, params[:requester_id]) unless params[:requester_id].blank?
    add_condition(TicketConstants::DEPARTMENT_ID_COLUMN, :is_in, params[:department_id]) unless params[:department_id].blank?
  end

  def add_tag_filter(params)
    add_condition('helpdesk_tags.id', :is_in, params[:tag_id]) unless params[:tag_id].blank?
  end

  def serialize_to_params(merge_params = {})
    params = {}
    params[:wf_type]        = self.class.name
    params[:wf_match]       = match
    params[:wf_model]       = model_class_name
    params[:wf_order]       = order
    params[:wf_order_type]  = order_type
    params[:wf_per_page]    = per_page
    params[:data_hash]      = query_hash
    params
  end
end
