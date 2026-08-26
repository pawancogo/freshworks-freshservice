# frozen_string_literal: false
module Dashboard::Search::FqlHelper
  ES_MAX_IDS_IN_CHUNKS = 250

  def to_fql_csv_notation(key:, values:, enclose_string: false, operator: nil)
    fql_str = ''
    exclude = operator.eql?('is_not_in')
    process_in_chunks(key, values, fql_str, enclose_string, exclude)
  end

  private

  def process_in_chunks(key, values, fql_str, enclose_string, exclude)
    null_included = values.include?('-1')
    process_unassigned_values(key, values, fql_str, exclude) if null_included
    values.each_slice(ES_MAX_IDS_IN_CHUNKS) do |ids|
      append_fql_string(key, ids, fql_str, enclose_string, exclude, fql_operator(key, fql_str, exclude))
    end
    fql_str = "(#{fql_str})" if (null_included && values.present?) || ((values.size / ES_MAX_IDS_IN_CHUNKS) > 0)
    fql_str
  end

  def process_unassigned_values(key, values, fql_str, exclude)
    values.delete('-1')
    fql_str << (exclude ? "(-#{key}:null)" : "(#{key}:null)")
  end

  def fql_operator(key, fql_str, exclude)
    return if fql_str.blank?
    # separating the chunks using OR operator
    exclude ? Search::Fql::AND_OPERATOR : Search::Fql::OR_OPERATOR
  end

  def append_fql_string(key, value, fql_str, enclose_string, exclude, operator = nil)
    return if value.blank?
    fql_str << (exclude ? "#{operator}(-#{key}:#{process_values(value, enclose_string)})" : "#{operator}(#{key}:#{process_values(value, enclose_string)})")
  end

  def process_values(values, enclose_string)
    enclose_string ? values.map { |val| "'#{val}'" }.join(',') : values.join(',')
  end
end
