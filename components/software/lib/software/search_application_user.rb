# frozen_string_literal: true
module Software
  class SearchApplicationUser
    SORT_TRANSFORM_FIELDS = {
      'sources' => 'source',
      'last_used' => 'last_seen',
      'first_used' => 'first_seen',
      'license' => 'contract',
      'staleness' => 'state',
      'usage_data' => 'usage_percentage',
      'allocated_date' => 'assigned_date'
    }

    def initialize(params, application_lookup_name)
      @page = (params['page'] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page]).to_i
      @per_page = (params['per_page'] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]).to_i
      @search_term = params['search_term']
      @sort_by = params['order_by']
      @sort_direction = params['order_type']
      @view_name = params['view_name'] if params['view_name'].present?
      @filter_params = JSON.parse(params['filter']) if params['filter'].present? && !params['filter'].eql?('all')
      @application_id = params['application_id']
      @application_lookup_name = application_lookup_name
    end

    def es_search
      begin
        query_hash = construct_query_hash
        query_handler = Search::V2::QueryHandler.new(query_hash)
        results = { application_users: query_handler.query_results }
        results[:meta] = { total_count: query_handler.total_entries } if results
        results
      rescue => e
        Rails.logger.error "Error while Application User search - #{e.message} - #{e.backtrace.first}"
        raise "Searchv2 exception"
      end
    end

    private

    attr_reader :page, :per_page, :search_term, :application_id, :sort_by, :sort_direction, :application_lookup_name, :filter_params, :view_name

    def construct_query_hash
      {
        account_id: Account.current.id,
        context: 'full_text_search',
        es_models: { 'softwareapplicationuser' => { model: 'Cmdb::ApplicationUser' } },
        current_page: page,
        offset: per_page * (page - 1),
        types: ['softwareapplicationuser'],
        es_params: construct_es_params,
        fallback: true
      }
    end

    def construct_es_params
      {
        search_term: search_term,
        account_id: Account.current.id,
        request_id: UUIDTools::UUID.timestamp_create.hexdigest,
        size: per_page,
        offset: per_page * (page - 1),
        from: per_page * (page - 1),
        freshquery: build_freshquery,
        sort_by: build_sort_query,
        sort_direction: sort_direction
      }
    end

    def build_freshquery
      filter_query = Software::ApplicationUserFilterHelper.new.build_filter_query(filter_params, application_id, application_lookup_name, view_name)
      search_query = build_search_query if search_term.present?
      fresh_query = [search_query, filter_query].compact
      fresh_query.each_with_index do |query, i|
        fresh_query[i] = "( #{query} )" if i > 0
      end
      fresh_query.join(' AND ')
    end

    def build_search_query
      search_query = Software::ApplicationUserConstants::SEARCH_FIELDS_NEW.map { |field| "~#{field}:'#{search_term}'" }.join(' OR ')
      if Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING.key?(application_lookup_name)
        inner_values = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING[application_lookup_name].values
        inner_values.each do |value|
          search_query += " OR ~#{value}:'#{search_term}'" if value.start_with?("df_string_")
        end
      end
      search_query
    end

    def build_sort_query
      usage_columns = Software::ApplicationUserConstants::DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING[application_lookup_name]
      if usage_columns&.key?(sort_by)
        sort_query = usage_columns[sort_by]
      else
        sort_query = SORT_TRANSFORM_FIELDS[sort_by] || sort_by
      end
      sort_query
    end
  end
end
