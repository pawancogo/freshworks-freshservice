# frozen_string_literal: true
module AuroraSearchService
  class Response < SearchService::Response
    def initialize(response)
      @response_object = response
      @records = response.body.blank? ? {} : get_valid_json(response.body)
      @total_entries = @records['raw_match_count'].to_i
      @error = @records['error']
    end

    private

    def get_hash(search_results, record_hash, model_and_assoc, account_id, global_table = false, options = {})
      type = model_and_assoc.keys.first
      filter_col = filter_by_column(model_and_assoc, type)
      items = (search_results['results'].presence || [])
      record_hash[type] = items
      return if items.empty?
      condition = { filter_col => items.map { |h| h['document_id'] } }
      condition[:account_id] = account_id unless global_table
      record_hash[type] = model_and_assoc[type][:model].constantize.where(condition).preload(model_and_assoc[type][:associations])
    end

    def get_result_set(search_results, record_hash, model_and_assoc)
      type = model_and_assoc.keys.first
      match_col = filter_by_column(model_and_assoc, type)
      search_results['results'].map do |item|
        document_id = item['document_id'].to_s
        record_hash[type].find { |record| record[match_col].to_s == document_id }
      end.compact
    end
  end
end
