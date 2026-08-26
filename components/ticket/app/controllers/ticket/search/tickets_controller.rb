module Ticket::Search
  class TicketsController < ApiSearch::SearchController
    def index
      fq_builder = Freshquery::Builder.new.query do |builder|
        builder[:account_id]    = current_account.id
        builder[:context]       = :search_ticket_api
        builder[:current_page]  = params[:page] ? params[:page].to_i : ApiSearchConstants::DEFAULT_PAGE
        builder[:types]         = ['ticket']
        builder[:es_models]     = ApiSearchConstants::TICKET_ASSOCIATIONS
        builder[:es_params]     = es_params
        builder[:query]         = params[:query]
      end
      response = fq_builder.response
      if response.valid?
        @items = response.items
        response_data = ::Ticket::TicketBlueprint.render_as_hash(@items, { view: :ticket_search_index_api, root: :results, **blueprinter_options })
        response_data[:total] = @items.length
        render_data(response_data)
      else
        render_errors response.errors, response.error_options
      end
    end

    private

      def blueprinter_options
        options = { mapping: Account.current.ticket_field_def.ff_alias_column_mapping.each_with_object({}) { |(key, _value), hash| hash[key] = Ticket::ApiTicketHelper.display_name(key) } }
        options.merge!(sideload_options: params[:include].presence || [])
        options
      end

      def set_time_zone
        Time.zone = ApiConstants::UTC
      end

      def es_params
        es_params = {}
        fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user).to_s
        es_params[:freshquery] = fq if fq.present?
        es_params[:page] = params[:page] ? params[:page].to_i : ApiSearchConstants::DEFAULT_PAGE # for offset calculation in search-service side
        es_params
      end
  end
end
