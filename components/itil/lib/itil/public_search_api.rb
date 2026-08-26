# frozen_string_literal: true
module Itil
  class PublicSearchApi
    include Dashboard::Search::QueryHelper
    include Itil::ApiSearchMethods

    attr_reader :items, :error_msg

    INDIVIDUAL_FILTER_TYPES = %w(workspace_id requester_id updated_at).freeze
    ARRAY_CONDITION_OPERATORS = { 'workspace_id' => 'is', 'requester_id' => 'is', 'updated_at' => 'is_greater_than' }.deep_freeze

    def initialize(request_params, filter, request_id = nil)
      @request_params = request_params
      @filter = filter
      @request_id = request_id
      @cname = request_params['type'].downcase
      @filter_id = filter.view || filter.filter_name
    end

    def load_objects_from_search
      filter.query.blank? ? load_objects_with_filter : load_objects_with_query
    end

    private

    def load_objects_with_filter
      load_data_hash
      handle_es_search_errors do
        es_filter_obj = Itil::ItilEsFilter.new(request_params, request_id)
        @items = es_filter_obj.filter(advanced_filter_hash?)
      end
    end

    def load_objects_with_query
      handle_es_search_errors do
        es_filter_obj = Itil::ItilEsFilter.new(request_params, request_id)
        @items = es_filter_obj.fetch_listview_records(load_public_index_fql)
      end
    end

    def load_data_hash
      load_with_saved_filter
      load_with_individual_filters
    end

    def load_with_saved_filter
      return if filter_id.blank?
      if !num?(filter_id) # default filter ids are keywords. Eg. my_open, deleted etc.
        load_with_default_filter(filter_id)
      else
        load_with_custom_saved_filter
      end
    end

    def load_with_default_filter(filter_name)
      filter_obj = Account.current.send("#{cname}_filters").new(Itil::Filters.const_get("Custom#{cname.camelize}Filter")::MODEL_NAME)
      @request_params[:data_hash] = filter_obj.default_filter(filter_name)
    end

    def load_with_custom_saved_filter
      custom_saved_filter = Account.current.send("#{cname}_filters").find_by(id: filter_id)
      load_default_filter("#{cname.classify}::Filter".constantize::DEFAULT_FILTER) and return if custom_saved_filter.nil? or !custom_saved_filter.has_permission?(User.current)
      @request_params[:workspace_id] = custom_saved_filter.workspace_id
      @request_params.merge!(custom_saved_filter.attributes['data'].except(:wf_order, :wf_order_type)) # attributes['data'] has data_hash/advanced_data_hash present.
    end

    def load_with_individual_filters
      individual_filters = fetch_individual_filters
      if advanced_filter_hash?
        @request_params[:advanced_data_hash]['all'] = request_params[:advanced_data_hash]['all'].presence || []
        individual_filters.each { |cond| @request_params[:advanced_data_hash]['all'] << cond }
      elsif basic_filter_hash?
        @request_params[:data_hash] += individual_filters
      else
        @request_params[:data_hash] = individual_filters
      end
    end

    def fetch_individual_filters
      load_workspace_id
      form_individual_filters(:array)
    end

    def load_workspace_id
      @request_params[:workspace_id] = if request_params[:workspace_id].blank?
        Workspace.primary_workspace_display_id
      elsif request_params[:workspace_id] == 0
        Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      else
        request_params[:workspace_id]
      end
    end

    def form_individual_filters(type)
      conditions = INDIVIDUAL_FILTER_TYPES.map do |field_type|
        value = fetch_value(field_type)
        send("fetch_#{type}_condition", field_type, value) if value.present?
      end.compact.flatten
      (type == :fql) ? conditions.join('') : conditions
    end

    def fetch_array_condition(field_type, value)
      arr_cond = [{ 'condition' => field_type, 'operator' => ARRAY_CONDITION_OPERATORS[field_type], 'value' => value, 'ff_name' => 'default' }]
      arr_cond += [{ 'condition' => 'deleted', 'operator' => 'is', 'value' => false }] if field_type == 'updated_at'
      arr_cond
    end

    def fetch_value(field_type)
      case field_type
      when 'workspace_id'
        request_params[:workspace_id].to_s
      when 'requester_id'
        filter.try(:requester_id)
      when 'updated_at'
        filter.try(:updated_since)
      end
    end

    def fetch_fql_condition(field_type, value)
      case field_type
      when 'workspace_id'
        (value == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? " AND #{workspace_permission('change')}" : " AND workspace_id:#{value} AND #{workspace_permission('change')}"
      when 'requester_id'
        " AND requester_id:#{value}"
      when 'updated_at'
        " AND (updated_at:>'#{Time.zone.parse(value).utc.iso8601}' AND deleted:false)"
      end
    end

    def load_public_index_fql
      fql = filter.query
      fql.gsub!('null', '0')
      load_workspace_id
      fql << form_individual_filters(:fql)
    end

    def num?(str)
      Integer(str)
    rescue ArgumentError
      false
    else
      true
    end

    def advanced_filter_hash?
      request_params[:advanced_data_hash].present?
    end

    def basic_filter_hash?
      request_params[:data_hash].present?
    end

    def request_params
      @request_params
    end

    def filter
      @filter
    end

    def request_id
      @request_id
    end

    def cname
      @cname
    end

    def filter_id
      @filter_id
    end
  end
end
