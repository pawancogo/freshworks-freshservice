# frozen_string_literal: true
module Itil
  module FilterHelper
    include Redis::TicketsRedis

    def create_filter(options = {})
      params = {
        filter_name: "Sample #{module_type.capitalize} Filter #{Time.zone.now}",
        data_hash: options[:query_hash] || get_filter_params[:query_hash],
        wf_model: "Itil::#{module_type.capitalize}".constantize
      }
      filter = "Itil::Filters::Custom#{module_type.capitalize}Filter".constantize.deserialize_from_params(params)
      filter.visibility = {
        visibility: options[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        user_id: options[:user_id] || @agent.id,
        group_id: nil
      }
      filter.workspace_id = options[:workspace_id] || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      filter.save
      filter
    end

    def filter_pattern(filter, wrap_params = true)
      result_hash = get_presentable_query_hash(filter)
      filter_data = {
        id: filter.id,
        name: filter.name,
        default: false,
        visibility: filter.accessible.visibility,
        user_id: filter.accessible.user_id,
        group_id: filter.accessible.group_id,
        query_hash: result_hash[:query_hash],
        order_by: filter.data[:wf_order],
        order_type: filter.data[:wf_order_type],
        per_page: filter.data[:wf_per_page],
        created_at: filter.created_at,
        updated_at: filter.updated_at
      }
      filter_data[:advanced_query_hash] = filter.data[:advanced_data_hash] if module_type == 'change'
      filter_data[:meta] = result_hash[:meta] if result_hash[:meta].present?
      wrap_params ? { "#{module_type}_filter": filter_data } : filter_data
    end

    def get_presentable_query_hash(filter)
      query_hash_class.new(filter.data[:data_hash].map { |h| h.with_indifferent_access }).to_json
    end

    def query_hash_class
      "::#{module_type.capitalize}::#{module_type.capitalize}FilterQueryHash".constantize
    end

    def redis_key
      "Itil::RedisKeys::ITIL_#{module_type.upcase}_FILTERS".constantize % { account_id: Account.current.id, user_id: User.current.id, session_id: nil }
    end

    def set_unsaved_filter_on_redis(empty_data_hash = false)
      value = { 'data_hash' => [{ 'condition' => 'workspace_id', 'operator' => 'is_in', 'ff_name' => 'default', 'datasource' => nil, 'value' => '1' }, { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'ff_name' => 'default', 'datasource' => nil, 'value' => 'two_months' }].to_json, 'filter_name' => 'all', 'wf_order' => 'created_at', 'wf_order_type' => 'desc', 'page' => '1', 'total_entries' => '0', 'unsaved_view' => 'true' }
      value['data_hash'] = '' if empty_data_hash
      set_tickets_redis_key(redis_key, value.to_json)
    end

    def remove_unsaved_filter_on_redis
      remove_tickets_redis_key(redis_key)
    end

    def get_filter_params
      {
        name: "Sample #{module_type.capitalize} Filter #{Time.zone.now}",
        query_hash: [
          {condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}
        ],
        order_by: ::Ticket::ApiTicketConstants::ORDER_BY.last,
        order_type: ::Ticket::ApiTicketConstants::ORDER_TYPE.first,
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
      }
    end

    # Matches Itil::QueryHashValidationHelper#supported_custom_field_names (strip _<account_id> suffix).
    def change_lookup_field_condition_name(field)
      field.name[0..(-Account.current.id.to_s.length - 2)]
    end

    def get_change_lookup_filter_params(lookup_field)
      lookup_value = User.where(active: 1).first
      params = get_filter_params
      params[:query_hash] = [{
        condition: change_lookup_field_condition_name(lookup_field),
        operator: 'is_in', type: 'custom_field',
        value: [{ id: lookup_value.id, name: lookup_value.email }],
        datasource: lookup_field.field_options[:data_source].to_i
      }]
      params
    end

    def change_lookup_filter_expected_query_hash(lookup_field, ws_id)
      lookup_value = User.where(active: 1).first
      [
        {
          'condition' => change_lookup_field_condition_name(lookup_field),
          'operator' => 'is_in',
          'value' => [lookup_value.id],
          'datasource' => lookup_field.field_options[:data_source].to_i,
          'type' => 'custom_field'
        },
        {
          'condition' => 'workspace_id',
          'operator' => 'is',
          'type' => 'default',
          'value' => ws_id
        }
      ]
    end

    def change_lookup_filter_expected_meta(lookup_field)
      lookup_value = User.where(active: 1).first
      [
        {
          'id': lookup_value.id,
          'value': lookup_value.name.to_s,
          'datasource': lookup_field.field_options[:data_source].to_i
        }.stringify_keys
      ]
    end
  end
end
