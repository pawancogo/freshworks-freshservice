# frozen_string_literal: true
module Filter
  class TicketEsFilter
    include Dashboard::Search::QueryHelper

    PERMITTED_ARGS = [:filter_name, :filter_key, :data_hash, :advanced_data_hash, :conditions, :page, :per_page, :query_hash, :advanced_query_hash, :wf_order, :wf_order_type, :search_preload_models, :requester_id, :department_id].freeze
    DEFAULT_CONDITIONS = [
      {
        'condition' => 'deleted', 'operator' => 'is', 'value' => false
      },
      {
        'condition' => 'spam', 'operator' => 'is', 'value' => false
      }
    ].deep_freeze

    ES_CONTEXT = {
      documents: 'ticketanalytics',
      search_type: 'Helpdesk::Ticket',
      context: :searchTicketApi
    }.freeze
    TAGS_FILTER = 'helpdesk_tags.name'.freeze

    attr_accessor :args, :next, :count, :offset

    def initialize(filter_params, request_id = nil)
      @args = filter_params.slice(*PERMITTED_ARGS).to_h.with_indifferent_access
      @args[:data_hash] = filter_params[:cached_filters][:data_hash] if filter_params.dig(:cached_filters, :data_hash)
      @next = true
      calc_tickets_offset
      @request_id = request_id
      @action = filter_params[:action] if filter_params.include?(:action)
      @filter_workspace_id = filter_params.dig(:workspace_id)
    end

    def filter(advanced = false)
      args[:conditions] = fetch_filter_conditions(advanced)
      add_query_params_filter(args[:conditions], advanced)
      get_ticket_ids(advanced ? transform_advanced_fields(args[:conditions], 'ticket') : transform_fields(args[:conditions], 'ticket', true))
    end

    private

    def fetch_filter_conditions(advanced = false)
      filter_hash = advanced ? args[:advanced_data_hash] : args[:data_hash]
      return DEFAULT_CONDITIONS if filter_hash.nil?
      conditions = filter_hash.is_a?(String) ? JSON.parse(filter_hash) : filter_hash
      conditions['all'] = conditions['all'].presence || [] if advanced
      unless %w(deleted spam).include?(args[:filter_name])
        advanced ? DEFAULT_CONDITIONS.each { |cond| conditions['all'] << cond } : (conditions += DEFAULT_CONDITIONS)
      end
      conditions
    end

    def get_ticket_ids(fql_query)
      fetch_listview_records(fql_query)
    end

    def build_search_payload(es_query)
      documents = [ES_CONTEXT[:search_type].demodulize.downcase]
      template = ES_CONTEXT[:context]
      params = search_args
      params[:freshquery] = es_query
      SearchService::Utils.construct_payload(documents, template, params)
    end

    def fetch_listview_records(fql_query)
      # Logger added for debugging purpose. Can be removed when not required.
      Rails.logger.info("Account ID: #{Account.current.id}, User ID: #{User.current.id}, fql_query: #{fql_query}")
      ticket_document = get_listview_document(fql_query)
      search_response = SearchClient::Client.new(Account.current.id, UUIDTools::UUID.timestamp_create.hexdigest, false, true).get_listview(ticket_document).records
      @count = search_response['total']
      skip_permission = shared_with_me? || ocs_responder_group_view?
      get_ticket_records(search_response['results'], !skip_permission)
    end

    def get_listview_document(es_query)
      ticket_document = SearchClient::SearchDocument.new('ticketanalytics')
      ticket_document.freshquery = es_query
      ticket_document.per_page = search_args[:size]
      ticket_document.page = search_args[:page]
      ticket_document.sort_by = search_args[:sort_by]
      ticket_document.sort_direction = search_args[:sort_direction]
      return ticket_document
    end

    def search_args
      # As search supports records only till 10k, when per_page is 30, the last page will have 10 left out records, which can be fetched using per_page 10 and page 1000
      args[:page], args[:per_page] = [1000, 10] if args[:page].to_i.eql?(334) && args[:per_page].to_i.eql?(30)
      {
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

    def calc_tickets_offset
      page_size = (args[:per_page] || ApiSearchConstants::MAX_ITEMS_PER_PAGE).to_i
      page_num = (args[:page] || ApiSearchConstants::DEFAULT_PAGE).to_i
      @offset = page_size * (page_num - 1)
    end

    # rubocop:disable Metrics/AbcSize
    def fetch_records(search_payload)
      ticket_ids = fetch_ticket_ids(search_payload)
      get_ticket_records(ticket_ids)
    end

    def get_ticket_records(ticket_ids, apply_permission = true)
      Rails.logger.debug("ES_Filter_Response - acc_id #{Account.current.id}, Filter #{args[:filter_name]}, Page #{search_args[:page]} ticket ids are #{ticket_ids.inspect}")
      preload_associations = args[:search_preload_models] || []
      filtered_tickets = ES_CONTEXT[:search_type].constantize.includes(preload_associations).where(account_id: Account.current.id, id: ticket_ids)
      filtered_tickets = filtered_tickets.permissible(User.current) if apply_permission
      filtered_tickets = filtered_tickets.order(Arel.sql("FIELD(id, #{ActiveRecord::Base.send(:sanitize_sql_array, ticket_ids.join(','))})")) if ticket_ids.present?
      filtered_tkts_size = filtered_tickets.size
      reset_pagy_data(filtered_tkts_size) if filtered_tkts_size != search_args[:size]
      if filtered_tkts_size != ticket_ids.size
        mismatch_ids = (ticket_ids.map { |tid| tid.to_i }) - (filtered_tickets.to_a.map { |t| t.id })
        mismatch_ids = mismatch_ids.select { |tid| Account.current.tickets.where(id: tid).blank? }
        Rails.logger.info("EsTicketsSizeMismatch - acc_id #{Account.current.id}, Filter #{args[:filter_name]}, Page #{search_args[:page]} mismatch ticket ids are #{mismatch_ids.inspect}")
      end
      filtered_tickets.to_a
    end
    # rubocop:enable Metrics/AbcSize

    def shared_with_me?
      args[:filter_name].eql?(Ticket::TicketsFilter::SHARED_WITH_ME_FILTER)
    end

    # For OCS "can_respond_to" view of tickets, skipping the existing privileges on tickets
    def ocs_responder_group_view?
      args[:filter_name].eql?('can_respond_to') && Account.current.oncall_scheduling_enabled?
    end

    def fetch_ticket_ids(search_payload)
        search_response = query(search_payload)
        search_response['results'].map { |rec| rec['id'] }
    end

    def query(search_payload)
      SearchService::Client.new(Account.current.id).query(search_payload, @request_id || UUIDTools::UUID.timestamp_create.hexdigest, { search_type: ES_CONTEXT[:context], timeout: 10 }).records
    end

    # For API V1 /tickets/view/{id}.json with ?email= or ?department_name= query params
    def add_query_params_filter(conditions, advanced)
      [:requester_id, :department_id].each do |type|
        if args[type].present?
          advanced ? conditions['all'].push({'condition' => type.to_s, 'operator' => 'is_in', 'ff_name' => 'default', 'value' => args[type] }) : conditions.push({'condition' => type.to_s, 'operator' => 'is_in', 'ff_name' => 'default', 'value' => args[type] })
        end
      end
    end

    def reset_pagy_data(filtered_tickets_size)
      @next = false
      @offset = 0 if filtered_tickets_size == 0
    end
  end

  class EsTicketsSizeMismatch < StandardError
  end
end
