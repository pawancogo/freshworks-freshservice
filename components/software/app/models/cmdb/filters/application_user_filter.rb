# rubocop:disable Style/FrozenStringLiteralComment
class Cmdb::Filters::ApplicationUserFilter < Wf::Filter
  include Software::ApplicationUserFilterConcern

  MODEL_NAME = 'Cmdb::ApplicationUser'

  def deserialize_from_params(params)
    @conditions = []

    self.model_class_name   = MODEL_NAME
    @page                   = params[:wf_page]
    @per_page               = params[:wf_per_page]
    @order_type             = params[:order_type]
    @order                  = params[:order]
    @includes               = params[:includes]
    @application            = params[:application]

    action_hash = parse_filter_params(params)
    action_hash.map(&:deep_symbolize_keys!)
    action_hash << default_filter(params[:view_name])
    action_hash.flatten!
    action_hash.compact!
    action_hash.each do |filter|
      if JSON_FILTER_CONDITIONS.include?(filter[:condition])
        @json_filters ||= { }
        @json_filters[filter[:condition]] = filter[:value]
        next
      end
      if filter[:condition] == 'state'
        filter = { condition: 'staleness', value: (filter[:value] == '0') ? false : true, operator: 'is' }
      end
      value = manipulate_filter_data(filter[:condition], filter[:value])
      add_condition(filter[:condition], filter[:operator].to_sym, value)
    end
    validate!
    return self
  end

  def default_filter(filter_name, from_export = false)
    filter_name = filter_name.present? ? filter_name.to_s.strip : 'all'
    self.name = filter_name
    DEFAULT_APPLICATION_USER_FILTERS[filter_name.to_sym]
  end

  def definition
    @definition ||= begin
      defs = super
      DEFAULT_FILTER_COLUMNS.each do |field, field_info|
        defs[field] = { container: field_info[:container] }.merge( Hash[*get_all_operators_for(field_info[:container]).map { |op| [op, field_info[:container]] }.flatten] )
      end
      defs
    end
  end

  def results
    @results ||= begin
      handle_empty_filter!
      construct_query_params
      Cmdb::ApplicationUser
        .where(@query_condition)
        .joins(@query_joins)
        .includes(@includes)
    end
    @results
  end

  def joins
    return unless name.eql?('deactivated')
    join_info = JOIN_INFO[:users]
    "#{join_info[:join_type]} join #{join_info[:table_name]} on #{join_info[:base_table]}.#{join_info[:base_col]} = #{join_info[:table_name]}.#{join_info[:join_col]} and #{join_info[:base_table]}.account_id = #{join_info[:table_name]}.account_id"
  end

  def get_all_operators_for(container)
    containers = Wf::Config.data_types[:application_user_filters][container]
    container_klass = Wf::Config.containers[containers.first].constantize
    container_klass.operators
  end

  private

  def construct_query_params
    @query_condition = sql_conditions
    FILTER_KEY_LITERALS_MAPPING.each do |filter_key, key_name|
      @query_condition[0].gsub!("cmdb_application_users.#{filter_key}", key_name)
    end if @query_condition.present?
    add_additional_conditions
    conditional_joins
  end

  def add_additional_conditions
    additional_conditions = USER_FILTER_ADDITIONAL_CONDITIONS[name.to_sym]
    additional_conditions = json_conditions(additional_conditions) if @json_filters.present?
    return unless additional_conditions.present?
    @query_condition[0] = (@query_condition[0].present? ? "#{@query_condition[0]} AND #{additional_conditions}" : additional_conditions)
    @query_condition << @application.minimum_usage_threshold if %w(active low_usage).include?(name)
  end

  def json_conditions(additional_conditions)
    json_conditional_query = ''
    @json_filters.each do |filter_key, filter_values|
      json_conditional_query << ' AND ' if json_conditional_query.present?
      filter_values = filter_values.split(',')
      filter_values.each do |value|
        json_conditional_query << ' OR ' if json_conditional_query.present?
        json_conditional_query << "JSON_CONTAINS(#{FILTER_KEY_LITERALS_MAPPING[filter_key.to_sym]} -> '$.\"#{filter_key}\"', '\"#{value}\"')"
      end
      json_conditional_query = "(#{json_conditional_query})"
    end
    (additional_conditions.present? ? "#{additional_conditions} AND (#{json_conditional_query})" : json_conditional_query)
  end

  def conditional_joins
    @query_joins = joins || ''
    return if @query_condition.empty?
    FILTER_JOIN_TABLES.each do |filter_key, join_tables|
      next if !@query_condition[0].include?(filter_key.to_s)
      join_tables.each do |join_table|
        join_info = JOIN_INFO[join_table]
        join_sql = " #{join_info[:join_type]} JOIN #{join_info[:table_name]} ON #{join_info[:base_table]}.#{join_info[:base_col]} = #{join_info[:table_name]}.#{join_info[:join_col]} AND #{join_info[:base_table]}.account_id = #{join_info[:table_name]}.account_id"
        join_sql += " AND #{join_info[:additional_condition]}" if join_info[:additional_condition].present?
        @query_joins << join_sql
      end
    end
  end

  def parse_filter_params(params)
    return [] if params[:filter].blank? || params[:filter].eql?('all')
    action_hash = params[:filter]
    action_hash = URI::DEFAULT_PARSER.unescape(params[:filter]) if !params[:filter].kind_of?(Array)
    action_hash = JSON.parse(action_hash)
    action_hash || []
  end

  def manipulate_filter_data(filter_condition, filter_value)
    map = FILTER_VALUE_LITERALS_MAPPING[filter_condition.to_sym]
    return filter_value unless map
    filter_value = filter_value.split(',').each_with_object([]) do |val, res|
      updated_val = map[val.to_sym]
      updated_val = updated_val.call if updated_val.instance_of?(Proc)
      res << updated_val
    end
    filter_value.join(',')
  end
end
