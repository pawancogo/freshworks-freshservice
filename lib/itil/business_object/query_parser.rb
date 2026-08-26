# frozen_string_literal: true

#  QueryParser#lego_query converts a query string formed using the following rules to a structure accepeted by LEGO
#  Rules for the query string
#    - each filter condition can have operators that are keys of FS_LEGO_FIELD_OPERATOR_MAP
#    - mutiple filter conditions can be appended using operators in CONDITIONAL_OPERATORS
#    - any operator in the query string should be enclosed in blank space eg. ' :> ', ' AND '
#    - field names in conditions is given as such
#    - values in conditions can be of 2 types numbers (written as such) and strings (enclosed in single quotes)
#    - mutiple values can be specified in an array for a field
#    - the entire query string should not be enclosed in any type of quotes and should have been encoded as such

#  eg. query string - field1_name : 'value1' AND field2_name :> 40 AND field3_name : ['val1', 'val2']

#  Regex used to parse conditions:
#  /^                                                     - match start of string
#    (?<field>                                            - start captured group :field
#      .*                                                 - match any character sequence
#    )                                                    - end captured group :name
#    (?<operator>                                         - start captured group :operator
#      (                                                  - start non captured group
#        #{FS_LEGO_FIELD_OPERATOR_MAP.keys.join('|')}.    - operators separated by |
#      )                                                  - end non captured group
#    )                                                    - end captured group :operator
#    (?<value>                                            - start captured group :value
#      .*                                                 - match any character sequence
#    )                                                    - end captured group :value
#  $/                                                     - match end of string

class Itil::BusinessObject::QueryParser
  attr_reader :errors

  CONDITIONAL_OPERATORS = ['AND']

  FS_LEGO_FIELD_OPERATOR_MAP = {
    ':<'  =>  '[lt]',
    ':>'  =>  '[gt]',
    ':>=' =>  '[gte]',
    ':<=' =>  '[lte]',
    ':'   =>  ''
  }

  def initialize(query_string = '')
    @query_string = query_string
  end

  # rubocop:disable Metrics/AbcSize
  def lego_query
    return {} if @query_string.blank?

    init_errors

    conditions_regex = Regexp.new(" (?:#{CONDITIONAL_OPERATORS.join('|')}) ")
    query_fields = @query_string.split(conditions_regex).map(&:strip)

    query_fields_regex = Regexp.new("^(?<field>.*)(?<operator> (#{FS_LEGO_FIELD_OPERATOR_MAP.keys.join('|')}) )(?<value>.*)$")

    parsed_queries = query_fields.map do |query|
      match_result = query.match(query_fields_regex)

      unless match_result
        set_error({name: query, message: I18n.t('validation.invalid_query')}) and return
      end

      {
        operator: match_result[:operator].strip,
        field_value_pair: [ match_result[:field].strip, match_result[:value].strip ],
        original_string: query
      }
    end

    parsed_queries.each_with_object({}) do |parsed_query, output|
      name = parsed_query[:field_value_pair].first
      value = parsed_query[:field_value_pair].last

      parsed_value = extract_value_from_string(value)

      unless parsed_value || (value =~ /^null$/)
        set_error({value: value, message: I18n.t('validation.invalid_query')}) and return
      end

      lego_query_key = name.concat(FS_LEGO_FIELD_OPERATOR_MAP[parsed_query[:operator]])
      output[lego_query_key] = parsed_value
    end.symbolize_keys!
  end
  # rubocop:enable Metrics/AbcSize

  private

  def extract_value_from_string(value_string)
    case value_string
    when /^\[(.*)\]$/
      Regexp.last_match.to_a.last.split(',').map! do |value|
        extract_value_from_string(value.strip)
      end
    when /^(\-?\d+)$/
      Regexp.last_match.to_a.last.to_i
    when /^'(.*)'$/
      Regexp.last_match.to_a.last.to_s
    else
      nil
    end
  end

  def init_errors
    @errors = {errors: []}
  end

  def set_error(data)
    @errors[:errors] << data
  end
end
