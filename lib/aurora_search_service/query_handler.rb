# frozen_string_literal: true
module AuroraSearchService
  class QueryHandler
    def initialize(args = {})
      @account_id       = args[:account_id]
      @es_models        = args[:es_models]
      @current_page     = args[:current_page]
      @offset           = args[:offset]
      @es_params        = args[:es_params]
      @records          = []
      @total_entries    = 0
      # TODO ember app
      # @templates        = args[:templates]
      @fallback         = args[:fallback]
      @global_table = args[:global_table]
      end

    def query_results
      begin
        search_results = AuroraSearchService::Client.new(account_id: @account_id).query(AuroraSearchService::Utils.construct_payload(@es_params), { search_type: 'template_name', timeout: 10 }, 'service_catalog')
        paginate_params = { page: @current_page.to_i, from: @offset, per_page: @es_params[:size] }
        @total_entries = search_results.total_entries
        @records = search_results.records_with_ar(@es_models, @account_id, paginate_params, @global_table)
      rescue => e
        Rails.logger.error "Aurora Search exception - #{e.message} - #{e.backtrace.first}"
        Sherlock::Agent.notice_error(e)
        raise "Aurora Search Searchv2 exception" if @fallback
        @records = Search::Utils.send(:wrap_paginate, [], @current_page, @offset, 0)
      end
      @records
    end
  end
end
