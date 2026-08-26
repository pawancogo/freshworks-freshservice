# frozen_string_literal: true
module FilterHelperMethods
  # Common for ITIL and Tickets Filter Controllers. Can be included in Ticket Filters Controller. Move common methods here.

  private

  def transform_queries(item, query_hash_key)
    result_hash = query_hash_class.new(item[query_hash_key], current_context, query_hash_key.eql?(:advanced_query_hash)).to_json
    item[query_hash_key] = result_hash[:query_hash]
    item[:meta] = result_hash[:meta] if result_hash[:meta].present?
  end
end
