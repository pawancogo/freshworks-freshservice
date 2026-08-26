# The module that makes the call to search libraries from App side
# The results returned from ES are then loaded from DB and wrapped
#
module Search
  module V2

    class QueryHandler
      attr_reader :total_entries
      
      def initialize(args={})
        @account_id       = args[:account_id]
        @search_context   = args[:context]
        @exact_match      = args[:exact_match]
        @es_models        = args[:es_models]
        @current_page     = args[:current_page]
        @offset           = args[:offset]
        @searchable_types = args[:types]
        @es_params        = args[:es_params]
        @locale           = args[:locale]
        @records          = []
        @total_entries    = 0
        # TODO ember app
        # @templates        = args[:templates]
        @fallback         = args[:fallback]
        @global_table = args[:global_table]
      end
      
      def query_results
        begin
          template_name = Search::Utils.get_template_id(@search_context, @exact_match)
          paginate_params = { page: @current_page.to_i, from: @offset, per_page: @es_params[:size] }
          request_id = @es_params.delete(:request_id)
          # Extract filter parameter to determine if we need to include deleted records
          only_deleted = @es_params[:filter] == 'trash'

          payload = ::SearchService::Utils.construct_payload(@searchable_types, template_name, @es_params)
          ::Rails.logger.info "Final JSON Payload: #{payload}"
          search_results = SearchService::Client.new(@account_id).query(
            payload,
            request_id,
            { search_type: template_name, timeout: 10 }
            )
          @total_entries = search_results.total_entries
          # Use only_deleted scope if filter == 'trash', otherwise use default scope (excludes deleted)
          @records = search_results.records_with_ar(@es_models, @account_id, paginate_params, @global_table, { only_deleted: only_deleted })
        rescue => e
          Rails.logger.error "Searchv2 exception - #{e.message} - #{e.backtrace.first}"
          NewRelic::Agent.notice_error(e)
          raise "Searchv2 exception - #{e.class}" if @fallback
          @records = Search::Utils.send(:wrap_paginate, [], @current_page, @offset, 0)
        end
        @records
      end

    end

  end
end