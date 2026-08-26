# rubocop:disable Style/FrozenStringLiteralComment
class Cmdb::Filters::ApplicationFilter < Wf::Filter
  include Software::ApplicationFilterConcern
  include CustomFilter

  MODEL_NAME = 'Cmdb::Application'

  JOIN_TABLES = [ 'cmdb_application_field_data' ]

  FILTER_KEY_LITERALS_MAPPING = {
    source: 'cmdb_source_mappings.source_id'
    }.deep_freeze

  def deserialize_from_params(params)
    @conditions = []
    @base_table = MODEL_NAME.constantize

    self.model_class_name   = MODEL_NAME
    @page                   = params[:wf_page]
    @per_page               = params[:wf_per_page]
    @order_type             = params[:order_type]
    @order_by               = params[:order_by]
    @includes               = params[:includes]
    @from_export            = params[:from_export]
    unless params[:filter].blank?
      self.name = params[:filter].to_s.strip
      construct_condition(params)
      validate!
    end
    return self
  end

  def definition
    @definition ||= begin
      defs = {}
      get_filter_columns
      @filter_columns.each do |field, field_info|
        defs[field] = { container: field_info[:container] }.merge( Hash[*get_all_operators_for(field_info[:container]).map { |op| [op, field_info[:container]] }.flatten] )
      end
      defs
    end
  end

  def results
    @results ||= begin
      handle_empty_filter!
      construct_query_params
      result = ''
      if @from_export
        result = Cmdb::Application.where(@query_condition).joins(@query_joins).includes(@includes)
      else
        result = Cmdb::Application.where(@query_condition).joins(@query_joins).includes(@includes).order(@order_clause).paginate(page: @page, per_page: @per_page)
      end
      result
    end
  end

  def get_all_operators_for(container)
    containers = Wf::Config.data_types[:application_filters][container]
    container_klass = Wf::Config.containers[containers.first].constantize
    container_klass.operators
  end

  private

  def get_filter_columns
    return if @filter_columns
    @filter_columns = DEFAULT_FILTER_COLUMNS
    @filter_columns.merge!(workspace_id: {container: :numeric_delimited})
    @filter_columns = @filter_columns.merge(custom_filter_columns)
  end

  def custom_filter_columns
    account.cmdb_application_form.field_to_column.each_with_object({}) do |column_map, custom_columns|
      column_name = column_map.last
      if column_name.starts_with?('cf_boolean')
        custom_columns[column_name.to_sym] = {container: :boolean}
      elsif column_name.starts_with?('cf_number')
        custom_columns[column_name.to_sym] = {container: :numeric_delimited}
      elsif column_name.starts_with?('cf_date')
        custom_columns[column_name.to_sym] = {container: :time}
      end
    end
  end

  def construct_condition(params)
    parse_filter_params(params).each do |filter|
      condition = account.cmdb_application_form.field_to_column[filter['condition']] || filter['condition']
      value = manipulate_filter_data(condition, filter['value'])
      add_condition(condition, filter['operator'], value)
    end
  end

  def construct_query_params
    @query_condition = sql_conditions
    FILTER_KEY_LITERALS_MAPPING.each do |filter_key, key_name|
      @query_condition[0].gsub!("cmdb_applications.#{filter_key}", key_name)
    end if @query_condition.present?
    @query_joins = ''
    custom_table_processing
    conditional_joins # for default filters
    return if @from_export
    order_by_col = (@order_by == 'application_type') ? "FIELD(#{@order_by}, #{Software::ApplicationConstants::APP_TYPE_IN_ORDER.join(', ')})" : @order_by
    table_name = nil
    if (join_info = JOIN_INFO[@order_by.to_sym]).present?
      target_join_col = join_info[:target_join_col] || 'id'
      @query_joins << " #{join_info[:join_type]} JOIN #{join_info[:table_name]} ON #{@base_table.table_name}.#{join_info[:join_col]} = #{join_info[:table_name]}.#{target_join_col}  AND #{@base_table.table_name}.account_id = #{join_info[:table_name]}.account_id "
      table_name = join_info[:table_name] + '.'
      order_by_col = 'name'
    end
    @order_clause = Arel.sql("#{table_name}#{order_by_col} #{@order_type}")
  end

  def conditional_joins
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

  def custom_table_processing
    @query_condition[0].gsub!('cmdb_applications.cf_', 'cmdb_application_field_data.cf_') if @query_condition.present?
    join_info = JOIN_INFO[:cmdb_application_field_data]
    !@query_condition.empty? && @query_condition[0].present? && JOIN_TABLES.each do |table_name|
      @query_joins << " #{join_info[:join_type]} JOIN #{join_info[:table_name]} ON #{@base_table.table_name}.#{join_info[:base_join_col]} = #{join_info[:table_name]}.#{join_info[:target_join_col]} AND #{@base_table.table_name}.account_id = #{join_info[:table_name]}.account_id " if @query_condition[0].include?(table_name)
    end
  end

  def manipulate_filter_data(filter_condition, filter_value)
    # will be used for manipulating filter data depending on front-end input. Data is expected to be id's instead of values.
    condition_key = filter_condition.starts_with?('cf_date'.freeze) ? 'cf_date' : filter_condition
    map = Software::ApplicationConstants::FILTER_LITERALS_MAPPING[condition_key.to_sym]
    return filter_value unless map
    filter_value = filter_value.split(',').each_with_object([]) do |val, res|
      updated_val = map[val.to_sym]
      updated_val = updated_val.call if updated_val.instance_of?(Proc)
      res << updated_val
    end
    filter_value.join(',')
  end

  def parse_filter_params(params)
    if params[:filter].present? && params[:filter] != 'all'.freeze
      action_hash = params[:filter]
      action_hash = URI::DEFAULT_PARSER.unescape params[:filter] if !params[:filter].kind_of?(Array)
      action_hash = JSON.parse(action_hash)
    end
    action_hash || []
  end
end
