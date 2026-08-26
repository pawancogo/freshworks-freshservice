# frozen_string_literal: true
module Itil
  class ItilEsFilter
    include Dashboard::Search::QueryHelper

    PERMITTED_ARGS = [:filter_name, :data_hash, :advanced_data_hash, :conditions, :page, :per_page, :query_hash, :advanced_query_hash, :wf_order, :wf_order_type, :search_preload_models]
    DEFAULT_CONDITIONS = [
      {
        'condition' => 'deleted', 'operator' => 'is', 'value' => false
      }
    ]

    ES_CONTEXT = {
      search_type: {
        change: 'Itil::Change',
        release: 'Itil::Release'
      },
      document: {
        change: 'changeanalytics',
        release: 'releaseanalytics'
      },
      account_association: {
        change: :itil_changes,
        release: :releases
      }
    }

    attr_reader :args, :next, :count, :offset, :type

    def initialize(filter_params, request_id = nil)
      @args = filter_params.slice(*PERMITTED_ARGS).to_h.with_indifferent_access
      @next = true
      calc_offset
      @type = filter_params[:type].downcase.to_sym
      @request_id = request_id
    end

    def filter(advanced = false)
      args[:conditions] = fetch_filter_conditions(advanced)
      transformed_fields = advanced ? transform_advanced_fields(args[:conditions], @type.to_s) : transform_fields(args[:conditions], @type.to_s)
      fetch_listview_records(transformed_fields)
    end

    def fetch_listview_records(fql_query)
      # Logger added for debugging purpose. Can be removed when not required.
      Rails.logger.info("Account ID: #{Account.current.id}, User ID: #{User.current.id}, fql_query: #{fql_query}, ITIL Module: #{@type}")
      module_document = get_listview_document(fql_query)
      search_response = SearchClient::Client.new(Account.current.id, @request_id, false, true).get_listview(module_document).records
      @count = search_response['total']
      get_module_records(search_response['results'])
    end

    private

    def calc_offset
      page_size = (args[:per_page] || ApiSearchConstants::MAX_ITEMS_PER_PAGE).to_i
      page_num = (args[:page] || ApiSearchConstants::DEFAULT_PAGE).to_i
      @offset = page_size * (page_num - 1)
    end

    def fetch_filter_conditions(advanced = false)
      filter_hash = advanced ? args[:advanced_data_hash] : args[:data_hash]
      return DEFAULT_CONDITIONS if filter_hash.nil?
      conditions = filter_hash.is_a?(String) ? JSON.parse(filter_hash) : filter_hash
      return conditions if args[:filter_name] == 'deleted'.freeze
      add_default_conditions(conditions, advanced)
    end

    def add_default_conditions(conditions, advanced)
      if advanced
        conditions['all'] = conditions['all'].presence || []
        DEFAULT_CONDITIONS.each { |cond| conditions['all'] << cond }
      else
        conditions += DEFAULT_CONDITIONS
      end
      conditions
    end

    def get_listview_document(es_query)
      module_document = SearchClient::SearchDocument.new(ES_CONTEXT[:document][@type])
      module_document.freshquery = es_query
      module_document.per_page = search_args[:size]
      module_document.page = search_args[:page]
      module_document.sort_by = search_args[:sort_by]
      module_document.sort_direction = search_args[:sort_direction]
      module_document
    end

    def search_args
      # As search supports records only till 10k, when per_page is 30, the last page will have 10 left out records, which can be fetched using per_page 10 and page 1000
      return @search_args if defined?(@search_args)
      args[:page], args[:per_page] = [1000, 10] if args[:page].to_i.eql?(334) && args[:per_page].to_i.eql?(30)
      @search_args = {
        sort_by: sanitised_sort_by,
        sort_direction: (args[:wf_order_type] || ApiSearchConstants::SORT_DIRECTION),
        size: (args[:per_page] || ApiSearchConstants::MAX_ITEMS_PER_PAGE).to_i,
        page: (args[:page] || ApiSearchConstants::DEFAULT_PAGE).to_i,
        account_id: Account.current.id
      }
    end

    def sanitised_sort_by
      return ApiSearchConstants::SORT_BY if args[:wf_order].blank?
      { 'status' => 'status_name' }.fetch(args[:wf_order], args[:wf_order])
    end

    def get_module_records(object_ids)
      Rails.logger.debug("ES_Filter_Response - ITIL Module - #{@type}, acc_id #{Account.current.id}, Filter #{args[:filter_name]}, Page #{search_args[:page]} object ids are #{object_ids.inspect}")
      filtered_objects = fetch_filtered_objects(object_ids)
      reset_pagy_data(object_ids.size) if object_ids.size != search_args[:size]
      log_mismatch_ids(object_ids, filtered_objects) if filtered_objects.size != object_ids.size
      filtered_objects.to_a
    end

    def fetch_filtered_objects(object_ids)
      preload_associations = args[:search_preload_models] || []
      filtered_objects = ES_CONTEXT[:search_type][@type].constantize.includes(preload_associations).where(account_id: Account.current.id, id: object_ids).permissible(User.current)
      filtered_objects = filtered_objects.order(Arel.sql("FIELD(id, #{ActiveRecord::Base.send(:sanitize_sql_array, object_ids.join(','))})")) if object_ids.present?
      filtered_objects
    end

    def reset_pagy_data(filtered_tickets_size)
      @next = false
      @offset = 0 if filtered_tickets_size == 0
    end

    # To log only the objects which are not present in database but present on search service
    def log_mismatch_ids(object_ids, filtered_objects)
      mismatch_ids = (object_ids.map { |tid| tid.to_i }) - (filtered_objects.to_a.map { |t| t.id })
      mismatch_ids = mismatch_ids.select { |tid| Account.current.send(ES_CONTEXT[:account_association][@type]).where(id: tid).blank? }
      Rails.logger.info("EsItilSizeMismatch - acc_id #{Account.current.id}, Filter #{args[:filter_name]}, Page #{search_args[:page]} mismatch object ids are #{mismatch_ids.inspect}")
    end
  end
end
