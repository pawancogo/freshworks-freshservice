module SearchService
  class Response
    attr_accessor :records, :total_entries, :error, :response_object

    delegate :total_time, :starttransfer_time, :appconnect_time, :pretransfer_time, :connect_time, :namelookup_time,
      :redirect_time, :headers, :code, :timed_out?, :request, :body, to: :response_object

    def initialize(response)
      @response_object = response
      @records = response.body.blank? ? {} : get_valid_json(response.body)
      @total_entries = @records['total'].to_i
      @error = @records['error']
    end

    attr_reader :total_entries, :records, :error

    def records_with_ar(model_and_assoc, account_id, paginate_params, global_table = false, options = {})
      record_hash = {}
      search_results = @records
      get_hash(search_results, record_hash, model_and_assoc, account_id, global_table, options)
      result_set = get_result_set(search_results, record_hash, model_and_assoc)
      Search::V2::PaginationWrapper.new(result_set, paginate_params.merge(total_entries: total_entries))
    end

    def records_with_ar_multi(model_and_assoc, account_id, paginate_params, template_names)
      record_hash = {}
      total = []
      result_set = []
      template_names.each do |template|
        handle_template(template, account_id, record_hash, model_and_assoc, result_set, total)
      end
      return result_set, total
    end

    private

    def handle_template(template, account_id, record_hash, model_and_assoc, result_set, total, options = {})
      search_results = @records['results'][template]
      get_hash(search_results, record_hash, model_and_assoc, account_id, false, options)
      result_set << get_result_set(search_results, record_hash, model_and_assoc)
      total << search_results['total']
    end

    def get_valid_json(data)
      begin
        JSON.parse(data)
      rescue JSON::ParserError
        {}
      end
    end

    def get_result_set(search_results, record_hash, model_and_assoc)
      result_set = search_results['results'].map do |item|
        match_col = filter_by_column(model_and_assoc, item['document'])
        detected = record_hash[item['document']].detect do |record|
          record[match_col].to_s == item['id'].to_s
        end

        item['highlight'].keys.each do |field|
          detected.send("highlight_#{field}=", [*item['highlight'][field]].join(' ... ')) if detected.respond_to?("highlight_#{field}=")
        end if item['highlight'].present?

        detected
      end.compact
      result_set
    end

    def get_hash(search_results, record_hash, model_and_assoc, account_id, global_table = false, options = {})
      (search_results['results'].presence || {}).group_by { |item| item['document'] }.each do |type, items|
        record_hash[type] = records_for_type(type, items, model_and_assoc, account_id, global_table, options)
      end
    end

    def records_for_type(type, items, model_and_assoc, account_id, global_table, options)
      return [] if items.empty?

      filter_col = filter_by_column(model_and_assoc, type)
      condition = { filter_col => items.map { |h| h['id'] } }
      condition[:account_id] = account_id unless global_table
      model_class = model_and_assoc[type][:model].constantize
      base_scope = base_scope_for_model(model_class, options)
      records = base_scope.where(condition)
      records = records.permissible if model_and_assoc[type][:permissible] == true
      records = apply_preload_if_needed(records, model_and_assoc, type)
      records.compact
    end

    def base_scope_for_model(model_class, options)
      (options[:only_deleted] && model_class.respond_to?(:only_deleted)) ? model_class.only_deleted : model_class
    end

    def apply_preload_if_needed(records, model_and_assoc, type)
      return records unless records.is_a?(ActiveRecord::Relation) && model_and_assoc[type][:associations].present?

      records.preload(model_and_assoc[type][:associations])
    end

    def filter_by_column(model_and_assoc, type)
      model_and_assoc[type].key?(:find_by) ? model_and_assoc[type][:find_by].to_sym : :id
    end
  end
end
