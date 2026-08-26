# frozen_string_literal: true
module TicketFiltersTestHelper

  def get_ticket_filter
    @account.ticket_filters.my_ticket_filters(@agent).last
  end

  def create_ticket_filter(options = {})
    params = {
      filter_name: "Sample Ticket Filter #{Time.now}",
      data_hash: options[:query_hash] || get_ticket_filter_params[:query_hash],
      wf_model: 'Helpdesk::Ticket',
      workspace_id: options[:workspace_id]
    }
    filter = Helpdesk::Filters::CustomTicketFilter.deserialize_from_params(params)
    filter.visibility = { 
      visibility: options[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], 
      user_id: options[:user_id] || @agent.id,
      group_id: options[:group_id] || nil
    }
    filter.workspace_id = options[:workspace_id] || nil
    filter.save
    filter
  end

  def create_advanced_ticket_filter(options = {})
    params = {
      filter_name: "Sample Ticket Filter #{Time.zone.now}",
      advanced_data_hash: options[:advanced_query_hash] || get_advanced_query_hash,
      wf_model: 'Helpdesk::Ticket',
      workspace_id: options[:workspace_id]
    }
    filter = Helpdesk::Filters::CustomTicketFilter.deserialize_from_params(params)
    filter.visibility = {
      visibility: options[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
      user_id: options[:user_id] || @agent.id,
      group_id: options[:group_id] || nil
    }
    filter.workspace_id = options[:workspace_id] || nil
    filter.save
    filter
  end

  def ticket_filter_pattern(filter, wrap_params = true)
    result_hash = get_presentable_query_hash(filter)
    filter_data = {
      id: filter.id,
      name: filter.name,
      default: false,
      visibility: filter.accessible.visibility,
      user_id: filter.accessible.user_id,
      group_id: filter.accessible.group_id,
      order_by: filter.data[:wf_order],
      order_type: filter.data[:wf_order_type],
      per_page: filter.data[:wf_per_page],
      created_at: filter.created_at,
      updated_at: filter.updated_at
    }.tap do |hsh|
      hsh[:query_hash] = filter.data[:data_hash].present? ? result_hash[:query_hash] : nil
      hsh[:advanced_query_hash] = filter.data[:advanced_data_hash].present? ? result_hash[:query_hash] : nil
      hsh[:advanced] = filter.data[:advanced_data_hash].present?
      hsh[:workspace_id] = filter.workspace_id if Workspace.multi_workspace_mode?
      hsh[:meta] = result_hash[:meta] if result_hash[:meta].present?
    end
    wrap_params ? { ticket_filter: filter_data } : filter_data
  end

  def get_presentable_query_hash(filter)
    if filter.data[:data_hash].present?
      query_hash_class.new(filter.data[:data_hash].map(&:with_indifferent_access)).to_json
    elsif filter.data[:advanced_data_hash].present?
      advanced_data_hash = filter.data[:advanced_data_hash].with_indifferent_access
      advanced_data_hash.each do |match_condition, value|
        advanced_data_hash[match_condition] = value.map(&:with_indifferent_access) if value.is_a?(Array)
      end
      query_hash_class.new(advanced_data_hash, Account.current, true).to_json
    end
  end

  def get_db_ticket_filter_names(user)
    db_filter_names = @account.ticket_filters.my_ticket_filters(user).map { |filter| filter.name }
    default_filter_names = ::Ticket::TicketsFilter.default_and_featured_views.map{ |h| h[:name]}
    db_filter_names.concat(default_filter_names)
  end

  def get_ticket_filter_params
    {
      name: "Sample Ticket Filter #{Time.now}",
      query_hash: [
        {condition: "responder_id", operator: "is_in", type: "default", value: ["1","2","3","4","5"]},
        {condition: "created_at", operator: "is_greater_than", type: "default", value: "six_months"},
        {condition: "ticket_type", operator: "is_in", type: "default", value: ["Incident"]}
      ],
      order_by: ::Ticket::ApiTicketConstants::ORDER_BY.last,
      order_type: ::Ticket::ApiTicketConstants::ORDER_TYPE.first,
      visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
    }
  end

  def get_advanced_query_hash
    {
      all: [
        { 'condition' => 'responder_id', 'operator' => 'is_in', 'type' => 'default', 'value' => %w(1 2 3 4 5) },
        { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'type' => 'default', 'value' => 'six_months' },
        { 'condition' => 'ticket_type', 'operator' => 'is_in', 'type' => 'default', 'value' => ['Incident'] }
      ],
      any: [
        { 'condition' => 'priority', 'operator' => 'is_in', 'type' => 'default', 'value' => %w(1 2) }
      ]
    }
  end

  # Matches Itil::QueryHashValidationHelper#supported_custom_field_names (strip _<account_id> suffix).
  def ticket_lookup_field_condition_name(field)
    field.name[0..(-Account.current.id.to_s.length - 2)]
  end

  def get_ticket_lookup_filter_params(lookup_field)
    lookup_value = User.where(active: 1).first
    params = get_ticket_filter_params
    params[:query_hash] = [{
      condition: ticket_lookup_field_condition_name(lookup_field),
      operator: 'is_in', type: 'custom_field',
      value: [{ id: lookup_value.id, name: lookup_value.email }],
      datasource: lookup_field.field_options['data_source'].to_i
    }]
    params
  end

  def ticket_lookup_filter_expected_query_hash(lookup_field)
    lookup_value = User.where(active: 1).first
    [
      {
        'condition': ticket_lookup_field_condition_name(lookup_field),
        'operator': 'is_in', 'value': [lookup_value.id.to_s],
        'datasource': lookup_field.field_options['data_source'].to_i, 'type': 'custom_field'
      }.stringify_keys
    ]
  end

  def ticket_lookup_filter_expected_meta(lookup_field)
    lookup_value = User.where(active: 1).first
    [
      {
        'id': lookup_value.id,
        'value': lookup_value.name.to_s,
        'datasource': lookup_field.field_options['data_source'].to_i
      }.stringify_keys
    ]
  end

  def query_hash_class
    ::Ticket::TicketFilterQueryHash
  end
end