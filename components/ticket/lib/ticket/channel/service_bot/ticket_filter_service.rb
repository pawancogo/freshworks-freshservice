# frozen_string_literal: true

module Ticket
  module Channel
    module ServiceBot
      class TicketFilterService
        def self.call(account:, parsed_params:, page:, per_page:)
          new(account: account, parsed_params: parsed_params, page: page, per_page: per_page).call
        end

        def initialize(account:, parsed_params:, page:, per_page:)
          @account       = account
          @parsed_params = parsed_params
          @page          = page
          @per_page      = per_page
        end

        def call
          query_handler = ::Search::V2::QueryHandler.new(
            account_id:   @account.id,
            context:      :search_ticket_api,
            es_models:    ::ApiSearchConstants::TICKET_FILTER_ASSOCIATIONS_WITH_NON_FILTERABLE_DATA,
            current_page: @page,
            per_page:     @per_page,
            types:        ['ticket'],
            es_params:    params_hash
          )
          { tickets: query_handler.query_results, total: query_handler.total_entries }
        end

        private

        def params_hash
          {
            freshquery:     @parsed_params,
            request_id:     ::UUIDTools::UUID.timestamp_create.hexdigest,
            search_term:    'this',
            offset:         @per_page * (@page - 1),
            size:           @per_page,
            from:           @per_page * (@page - 1),
            sort_by:        'created_at',
            sort_direction: 'desc'
          }
        end
      end
    end
  end
end
