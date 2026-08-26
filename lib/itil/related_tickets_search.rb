module Itil::RelatedTicketsSearch

  def search_related_tickets ticket, search_string=nil
    search_string = (search_string.blank? ? ticket.subject : search_string)
    exact_match = SearchUtil.es_exact_match?(search_string)
    account_id = ticket.account_id
    Search::V2::QueryHandler.new({
      account_id:   account_id,
      context:      :add_child_ticket_search,
      exact_match:  exact_match,
      es_models:    { 'ticket' => { model: 'Helpdesk::Ticket', associations: [:requester, :responder, :ticket_states, :ticket_status] }},
      types:        ['ticket'],
      es_params:    Hash.new.tap do |es_params|
        es_params[:search_term] = Search::Utils.extract_term search_string, exact_match
        es_params[:account_id] = account_id
        es_params[:size] = 10
        es_params[:ticket_display_id] = ticket.display_id
        # es_params[:ticket_ticket_type_ids] excludes specified ticket types from the search result.
        es_params[:ticket_ticket_type_ids] = ticket.service_request? ? [TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::ALERT]] : []
        fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user).to_s
        fq = WorkspaceStrategies::Scoper::AssociationScoper.new({ workspace_id: ticket.workspace_id, fresh_query: fq }).call_es_scope
        es_params[:freshquery] = fq if fq.present?
      end,
      locale:       nil
    }).query_results
  end

  def search_related_parent_tickets(ticket, search_string = nil)
    search_string = search_string.presence || ticket.subject
    exact_match = SearchUtil.es_exact_match?(search_string)
    account_id = ticket.account_id
    Search::V2::QueryHandler.new({
      account_id:   account_id,
      context:      :filtered_ticket_search,
      exact_match:  exact_match,
      es_models:    { 'ticket' => { model: 'Helpdesk::Ticket', associations: [:requester, :responder, :ticket_states, :ticket_status] }},
      types:        ['ticket'],
      es_params:    Hash.new.tap do |es_params|
        es_params[:search_term] = Search::Utils.extract_term search_string, exact_match
        es_params[:account_id] = account_id
        es_params[:size] = 10
        es_params[:ticket_display_id] = ticket.display_id
        # es_params[:ticket_ticket_type_ids] excludes specified ticket types from the search result.
        es_params[:ticket_ticket_type_ids] = ticket.service_request? ? [TicketConstants::ESM_TICKET_TYPES_BY_NAME[TicketConstants::ALERT]] : []
        fq = Workspace::PermissibleQuery::TicketsGlobalSearch.build(current_user).to_s
        fq = WorkspaceStrategies::Scoper::AssociationScoper.new({ workspace_id: ticket.workspace_id, fresh_query: fq }).call_es_scope
        fq += " AND (-display_id: #{ticket.display_id} AND -itil_ticket_hierarchy: 1)"
        es_params[:freshquery] = fq if fq.present?
      end,
      locale:       nil
    }).query_results
  end
end