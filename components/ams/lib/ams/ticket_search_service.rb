# frozen_string_literal: true
# Ex1 params = { ticket_type: 1 }
# Ex2 params = { ticket_type: 8, search_string: 'test' }

module Ams
  class TicketSearchService
    attr_reader :params
    def initialize(params:)
      @params = params.symbolize_keys!
    end

    def call
      search_ticket
    end

    private

    def search_ticket
      res = Search::V2::QueryHandler.new({
        account_id:   Account.current.id,
        context:      search_context,
        exact_match:  false,
        es_models:    es_models,
        types:        ['ticket'],
        es_params:    es_params,
        locale:       nil
      }).query_results
      res
    end

    def es_models
      { 'ticket' => { model: 'Helpdesk::Ticket', associations: [:requester, :ticket_status] }}
    end

    def es_params
      search_string = params[:search_string]
      exact_match = SearchUtil.es_exact_match?(search_string)
      Hash.new.tap do |hsh|
        hsh[:search_term] = Search::Utils.extract_term(search_string, exact_match) if search_string
        hsh[:account_id] = Account.current.id
        hsh[:size] = 30
        hsh[:freshquery] = freshquery
      end
    end

    def freshquery
      return ams_freshquery if scoped_ticket_freshquery.blank?
      "#{ams_freshquery} AND #{scoped_ticket_freshquery}"
    end

    def scoped_ticket_freshquery
      Workspace::PermissibleQuery::TicketsGlobalSearch.build(User.current).to_s || ''
    end

    def search_context
      params[:search_string].present? ?  :tickets_global_search : :search_ticket_api
    end

    def ams_freshquery
      return source_fquery unless params[:ticket_type]
      "#{ticket_type_fquery} AND (#{source_fquery})"
    end

    def source_fquery
      Search::Utils.build_freshquery({ 'source': TicketConstants::SOURCE_KEYS_BY_NAME['alerts']} )
    end

    def ticket_type_fquery
      Search::Utils.build_freshquery({ 'ticket_type_id': ticket_type_id} )
    end

    def ticket_type_id
      return default_ticket_type_id unless TicketConstants::ESM_TICKET_TYPES_BY_NAME.value?(params[:ticket_type].to_i)
      params[:ticket_type]
    end

    # default is incident's ticket_type_id
    def default_ticket_type_id
      TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::INCIDENT]
    end
  end
end
