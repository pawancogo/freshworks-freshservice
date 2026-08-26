# rubocop:disable Style/FrozenStringLiteralComment
module CustomFilter
  # Include this Module to filter by Null.
  def add_condition_at(index, condition_key, operator_key, values = [])
    # This method is overridde to include NULL values along with other values in any type of container. For eg: You can filter a column that has the values 1 OR 2 OR NULL
    # condition_key - column name to be filtered
    # operator_key - the operator such as :is, :is_in, :is_after, :is_after
    # value - comma separated list of values to be filtered, (can include NULL)
    # output - Creates a list of containers in '@conditions' with the corresponding container. @null_conditions contains all the operators for which null conditions must be filtered.
    values = format_values(values)
    condition_key = format_key(condition_key)
    operator_key = format_key(operator_key)
    @null_conditions ||= Set.new
    unless valid_operator?(condition_key, operator_key)
      opers = definition[condition_key]
      return unless opers
      operator_key = first_sorted_operator(opers)
    end
    values[0] = handle_null_condition(condition_key, values, index) if values[0].present? && values[0].include?('NULL'.freeze)
    return if values[0].empty?
    index += 1 if @null_conditions.include?(condition_key)
    condition = Wf::FilterCondition.new(self, condition_key, operator_key, container_for(condition_key, operator_key), values)
    @conditions.insert(index, condition)
  end

  def sql_conditions
    # This method is overridden to include NULL values while filtering. For eg: ( Table.col in (1,2,3) OR Table.col is NULL ), ( Table.col1 is NULL ), etc
    # input - This function operates on '@conditions' and '@null_conditions'
    # output - Array of string which comprise all the sql conditions.
    @sql_conditions ||= begin
      join_sql_condition(false, [''])
    end
  end

  private

  def format_values(values)
    values = [values] unless values.instance_of?(Array)
    values.collect { |v| v.to_s }
  end

  def format_key(key)
    key.is_a?(String) ? key.to_sym : key
  end

  def handle_null_condition(condition_key, values, index)
    condition_null = Wf::FilterCondition.new(self, condition_key, :is_not_provided, :nil, values)
    @conditions.insert(index, condition_null)
    values[0] = (values[0].split(',') - ['NULL'.freeze]).join(',')
    @null_conditions.add(condition_key) if values[0].present?
    values[0]
  end

  def join_sql_condition(flag = false, all_sql_conditions = [''])
    condition_at(0) if size > 0
    0.upto(size - 1) do |index|
      condition = condition_at(index)
      sql_condition = condition.container.sql_condition
      all_sql_conditions[0] = add_sql_operator(all_sql_conditions[0])
      if flag
        all_sql_conditions = last_or_condition(all_sql_conditions, sql_condition, condition)
        flag = false
        next
      end
      if @null_conditions.include?(condition.key)
        flag = true
        all_sql_conditions[0] << ' ( '.freeze
        @match = :any
      end
      all_sql_conditions = add_sql_condition(all_sql_conditions, sql_condition)
    end
    all_sql_conditions
  end

  def add_sql_operator(sql_condition)
    sql_condition << ( ( match.to_sym == :any ) ? '  OR' : ' AND ') if sql_condition.size > 0
    sql_condition
  end

  def last_or_condition(all_sql_conditions, sql_condition, condition)
    all_sql_conditions = add_sql_condition(all_sql_conditions, sql_condition)
    all_sql_conditions[0] << ' ) '.freeze
    @match = :all
    @null_conditions.delete(condition.key)
    all_sql_conditions
  end

  def add_sql_condition(all_sql_conditions, sql_condition)
    all_sql_conditions[0] << sql_condition[0]
    sql_condition[1..-1].each do |c|
      all_sql_conditions << c
    end
    all_sql_conditions
  end
end
