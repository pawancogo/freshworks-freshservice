# frozen_string_literal: true

module Workflow::RangeQueryHelper
  RELATIVE_DATE_FILTER = {
    'exactly_ago' => ['', -1],
    'exactly_away' => ['', 1],
    'atleast_ago' => ['[lt]', -1],
    'not_atleast_ago' => ['[gt]', -1],
    'atleast_away' => ['[gte]', 1],
    'not_atleast_away' => ['[lt]', 1]
  }

  ABSOLUTE_DATE_FILTER = {
    'is' => '',
    'greater_than' => '[gt]',
    'less_than' => '[lt]',
    'greater_than_or_eql' => '[gte]',
    'less_than_or_eql' => '[lt]'
  }

  DATE_FORMAT = '%F' # YYYY-MM-DD
  DATE_TIME_FORMAT = '%Y-%m-%dT%H:%M:%SZ' # YYYY-MM-DDTHH:mm:ssZ

  def resolve_abs_condition_value(condition)
    return unless ABSOLUTE_DATE_FILTER.key?(condition[:operator])
    return (condition[:value] = lego_query_format_time((lego_query_context(:field_type).eql?('DATE_TIME') ? condition[:value].beginning_of_day.utc : condition[:value].beginning_of_day))) if condition[:value].is_a?(Time)
    condition[:value] = (lego_query_format_time(Time.parse(condition[:value])) rescue nil)
  end

  def set_lego_query_context(condition, field_type)
    @_condition_context = { name: condition[:name], operator: condition[:operator], value: condition[:value], field_type: field_type }
    resolve_abs_condition_value(condition)
    @_condition_context[:value] = condition[:value]
  end

  def lego_query_context(key)
    @_condition_context[key] if defined? @_condition_context
  end

  # Range queries for date and date time field
  def lego_query_for_date_and_date_time_field
    return query_for_date_time_exact_match if  date_time_equality_operator?

    query_for_date_time_non_exact_match
  end

  # when field type is DATE_TIME and operator is (is, exactly ago or away, is not exactly ago or away) in such case we need to form a range query like date_in_lego >= start_date && date_in_lego < end_date
  # This query is required because in case of DATE_TIME field user won't provide specific time in RHS value so we are forming a query with given date as start_date and given_date + 1 as end_date
  def query_for_date_time_exact_match
    { "#{lego_query_context(:name)}[gte]" => start_date_for_exact_match,
      "#{lego_query_context(:name)}[lt]" => end_date_for_exact_match }
  end

  def start_date_for_exact_match
    return lego_query_context(:value) if lego_query_context(:operator).eql?('is')
    lego_query_format_time(current_time + relative_date_filter_value.day)
  end

  def end_date_for_exact_match
    return (lego_query_format_time(Time.parse(lego_query_context(:value)) + 1.day) rescue nil) if lego_query_context(:operator).eql?('is')
    lego_query_format_time(current_time + relative_date_filter_value.day + 1.day)
  end

  def query_for_date_time_non_exact_match
    { "#{lego_query_context(:name)}#{lego_operator_for_non_exact_match}" => value_for_non_exact_match }
  end

  def lego_operator_for_non_exact_match
    return ABSOLUTE_DATE_FILTER[lego_query_context(:operator)] if absolute_date_filter_operator?
    RELATIVE_DATE_FILTER[lego_query_context(:operator)][0]
  end

  # rubocop:disable Metrics/AbcSize
  def value_for_non_exact_match
    return (lego_query_format_time(Time.parse(lego_query_context(:value)) + 1.day) rescue nil) if lego_query_context(:operator).eql?('less_than_or_eql')
    return lego_query_context(:value) if absolute_date_filter_operator?
    return lego_query_format_time(current_time + relative_date_filter_value.day + 1.day) if lego_query_context(:operator).eql?('atleast_ago')
    lego_query_format_time(current_time + relative_date_filter_value.day)
  end
  # rubocop:enable Metrics/AbcSize

  def relative_date_filter_value
    RELATIVE_DATE_FILTER[lego_query_context(:operator)][1] * lego_query_context(:value).to_i
  end

  def absolute_date_filter_operator?
    ABSOLUTE_DATE_FILTER.key?(lego_query_context(:operator))
  end

  def date_time_equality_operator?
    lego_query_context(:field_type).eql?('DATE_TIME') && (relative_date_filter_equality_operator? || lego_query_context(:operator).eql?('is'))
  end

  def relative_date_filter_equality_operator?
    lego_query_context(:operator).eql?('exactly_ago') || lego_query_context(:operator).eql?('exactly_away')
  end

  def current_time
    lego_query_context(:field_type).eql?('DATE') ? Time.zone.now.beginning_of_day : Time.zone.now.beginning_of_day.utc
  end

  def lego_query_format_time(time)
    format_value = time.strftime(lego_query_format_exp) rescue nil
    format_value
  end

  def lego_query_format_exp
    lego_query_context(:field_type).eql?('DATE') ? DATE_FORMAT : DATE_TIME_FORMAT
  end
end
