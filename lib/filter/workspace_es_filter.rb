# frozen_string_literal: true
module Filter
  class WorkspaceEsFilter
    include Dashboard::Search::QueryHelper

    PERMITTED_ARGS = %i(data_hash page per_page wf_order wf_order_type query).freeze

    DEFAULT_CONDITIONS = [
      {
        'condition' => 'state', 'operator' => 'is', 'value' => Workspace::ACTIVE_STATE
      }
    ].deep_freeze

    MANDATORY_CONDITIONS = [
      { 'condition' => 'display_id', 'operator' => 'greater_than', 'value' => '2' },
      { 'condition' => 'state', 'operator' => 'is_not_in', 'value' => Workspace::ARCHIVED_STATE }
    ].deep_freeze

    attr_accessor :args, :next, :count, :offset

    def initialize(filter_params)
      @args = filter_params.slice(*PERMITTED_ARGS).to_h.with_indifferent_access
      @args[:data_hash] = filter_params[:data_hash]
      @args[:query] = filter_params[:query]
      if filter_params[:wf_order]
        @args[:wf_order] = filter_params[:wf_order]
        @args[:wf_order_type] = filter_params[:wf_order_type]
      else
        @args[:wf_order] = workspace_service.entity::DEFAULT_ORDER
        @args[:wf_order_type] = workspace_service.entity::DEFAULT_ORDER_TYPE
      end
      @next = true
      calc_workspaces_offset
    end

    def filter
      args[:conditions] = fetch_filter_conditions
      args[:conditions].concat(MANDATORY_CONDITIONS)
      fql_query = transform_fields(args[:conditions], 'workspace')
      # if direct_fql query is present, then append the query to the default conditions
      # This is applicable for public API calls where the query is passed as a parameter
      fql_query += " AND (#{args[:query]})" if args[:query].present?
      fetch_listview_records(fql_query)
    end

    private

    def workspace_service
      @service ||= WorkspaceService::Manager.get_service
    end

    def fetch_filter_conditions
      filter_hash = args[:data_hash]
      return DEFAULT_CONDITIONS if filter_hash.blank?
      filter_hash.is_a?(String) ? JSON.parse(filter_hash) : filter_hash
    end

    def fetch_listview_records(fql_query)
      # Logger added for debugging purpose. Can be removed when not required.
      Rails.logger.info("Account ID: #{Account.current.id}, User ID: #{User.current.id}, fql_query: #{fql_query}")
      workspace_document = get_listview_document(fql_query)
      search_response = SearchClient::Client.new(Account.current.id, UUIDTools::UUID.timestamp_create.hexdigest, false, true).get_listview(workspace_document).records
      @count = search_response['total']
      return empty_result if @count.zero?
      get_workspace_records(search_response['results'], true)
    end

    def get_listview_document(es_query)
      workspace_document = SearchClient::SearchDocument.new('workspaceanalytics')
      workspace_document.freshquery = es_query
      workspace_document.per_page = search_args[:size]
      workspace_document.page = search_args[:page]
      workspace_document.sort_by = search_args[:sort_by]
      workspace_document.sort_direction = search_args[:sort_direction]
      workspace_document
    end

    def search_args
      # As search supports records only till 10k, when per_page is 30, the last page will have 10 left out records, which can be fetched using per_page 10 and page 1000
      args[:page], args[:per_page] = [1000, 10] if args[:page].to_i.eql?(334) && args[:per_page].to_i.eql?(30)
      {
        sort_by: (args[:wf_order] || ApiSearchConstants::SORT_BY),
        sort_direction: (args[:wf_order_type] || ApiSearchConstants::SORT_DIRECTION),
        size: (args[:per_page] || ApiSearchConstants::MAX_ITEMS_PER_PAGE).to_i,
        page: (args[:page] || ApiSearchConstants::DEFAULT_PAGE).to_i,
        account_id: Account.current.id
      }
    end

    def calc_workspaces_offset
      @page_size = (args[:per_page] || ApiSearchConstants::MAX_ITEMS_PER_PAGE).to_i
      @page_num = (args[:page] || ApiSearchConstants::DEFAULT_PAGE).to_i
    end

    def get_workspace_records(workspace_ids, apply_permission = true)
      Rails.logger.debug("ES_Filter_Response - acc_id #{Account.current.id}, Filter #{args[:filter_name]}, Page #{search_args[:page]} workspace ids are #{workspace_ids.inspect}")
      return empty_result if workspace_ids.blank?
      filtered_workspaces = workspace_service.entity.where(id: workspace_ids).unscope(:order)
      filtered_workspaces = filtered_workspaces.order(Arel.sql("FIELD(id, #{ActiveRecord::Base.send(:sanitize_sql_array, workspace_ids.join(','))})"))
      filtered_ws_size = filtered_workspaces.size
      reset_pagy_data(filtered_ws_size) if filtered_ws_size != search_args[:size]
      if filtered_ws_size != workspace_ids.size
        # Fetch all existing workspace IDs in one query
        existing_workspace_ids = Account.current.workspaces.where(id: workspace_ids).ids
        # Subtract existing IDs to find mismatched IDs
        mismatch_ids = workspace_ids.map(&:to_i) - existing_workspace_ids
        Rails.logger.info("EsWorkspacesSizeMismatch - acc_id #{Account.current.id}, Filter #{args[:filter_name]}, Page #{search_args[:page]} mismatch workspace ids are #{mismatch_ids.inspect}")
      end

      [filtered_workspaces, build_meta]
    end

    def build_meta
      meta_info = {}
      # Calculate meta data for Elasticsearch results
      meta_info[:meta] = {
        "total_items": @count,
        "total_pages": (@count.to_f / (@args[:per_page]&.to_i || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page].to_i)).ceil, # Use ceil for accurate page count
        "current_page": @args[:page] || ApiConstants::DEFAULT_PAGINATE_OPTIONS[:page],
        "source": Workspace::ES_SOURCE
      }
      meta_info
    end

    def reset_pagy_data(filtered_workspaces_size)
      @next = false
    end

    def empty_result
      [[], {}]
    end
    def transform_filter(field_name, values, field_operator = nil)
      return transform_date_field(field_name, values, field_operator) if FIELDS_SKIP_ENCODING.include?field_name
      if NULL_VALUE_FIELDS.include?field_name and values.include?('-1')
        values.delete('-1')
        values.push('0')
      end
      enclose_string = field_name.start_with?("cf_date")
      to_fql_csv_notation(key: field_name, values: values, enclose_string: enclose_string, operator: field_operator)
    end
  end
end
