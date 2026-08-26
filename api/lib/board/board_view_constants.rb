# frozen_string_literal: true
module Board::BoardViewConstants
  # cname, board_type, root_key, editable_privilege, validation, permitted_params, filter_query_hash
  BOARD_VIEW_MODULES = [
    ['ticket', :ticket_boards, :tickets, :edit_ticket_properties, Board::TicketViewValidation, Board::Constants::TICKET_VIEW_PERMITTED_PARAMS, ::Ticket::TicketFilterQueryHash,
     %w(id requester_id responder_id status source deleted display_id group_id subject priority ticket_type due_by frDueBy workspace_id), 'helpdesk_tickets']
  ]
  BOARD_TYPES = Hash[BOARD_VIEW_MODULES.map { |m| [m[0], m[1]] }]
  BOARD_ROOT_KEYS = Hash[BOARD_VIEW_MODULES.map { |m| [m[0], m[2]] }]
  BOARD_EDIT_PRIVILEGE = Hash[BOARD_VIEW_MODULES.map { |m| [m[0], m[3]] }]
  BOARD_VALIDATIONS = Hash[BOARD_VIEW_MODULES.map { |m| [m[0], m[4]] }]
  BOARD_PERMITTED_PARAMS = Hash[BOARD_VIEW_MODULES.map { |m| [m[0], m[5]] }]
  BOARD_FILTER_QUERY_HASH = Hash[BOARD_VIEW_MODULES.map { |m| [m[0], m[6]] }]
  BOARD_SELECT_ONLY = Hash[BOARD_VIEW_MODULES.map { |m| [m[0], m[7]] }]
  BOARD_ITEMS_TABLE = Hash[BOARD_VIEW_MODULES.map { |m| [m[0], m[8]] }]
end
