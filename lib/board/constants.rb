# frozen_string_literal: true
module Board::Constants
  PERMITTED_FIELDS = [:name, :visibility, :group_id, :column_order, :query_hash, :wip_limit, :custom_sort, :parent_id, :workspace_id,
    wip_limit: [:column_id, :limit]]
  PERMITTED_DEFAULT_BOARD_FIELDS = [:column_order, :wip_limit, :custom_sort, :workspace_id, wip_limit: [:column_id, :limit]]
  PERMITTED_COLUMN_CONFIG = [:column_id, :card_order, :last_loaded_entity]

  MAPPINGS_LIMIT = 300
  COLUMN_ORDER_MAX_LIMIT = 300
  CARD_ORDER_MAX_LIMIT = 300
  WIP_LIMIT_MAX = 99
  WIP_LIMIT_MIN = 1

  MODULE_CONFIG = [
    [1, :ticket, Board::TicketBoard, Helpdesk::Ticket]
  ]

  MODULE_NAME_VS_TYPE = Hash[MODULE_CONFIG.map { |m| [m[1], m[0]] }]
  MODULE_TYPE_VS_NAME = Hash[MODULE_CONFIG.map { |m| [m[0], m[1]] }]
  MODULE_TYPE_VS_BOARD_MODEL = Hash[MODULE_CONFIG.map { |m| [m[0], m[2]] }]
  MODULE_TYPE_VS_MODEL = Hash[MODULE_CONFIG.map { |m| [m[0], m[3]] }]

  # board id/name, module_model, data_hash
  DEFAULT_BOARDS_CONFIG = [
    [
      'my_board',
      Helpdesk::Ticket,
      [
        { 'condition' => 'responder_id', 'operator' => 'is_in', 'value' => ['-1', '0'] },
        { 'condition' => 'created_at', 'operator' => 'is_greater_than', 'value' => 'six_months' }
      ]
    ]
  ]

  DEFAULT_BOARD_NAME_KEYS = DEFAULT_BOARDS_CONFIG.map { |m| m[0] }
  DEFAULT_BOARDS_MODULE_MODEL = Hash[DEFAULT_BOARDS_CONFIG.map { |m| [m[0], m[1]] }]
  DEFAULT_BOARDS_DATA_HASH = Hash[DEFAULT_BOARDS_CONFIG.map { |m| [m[0], m[2]] }]

  # Ticket Board Constants

  TICKET_COLUMN_CONFIG = [
    [1, :status]
  ]

  TICKET_COLUMN_NAME_VS_TYPE = Hash[TICKET_COLUMN_CONFIG.map { |m| [m[1], m[0]] }]
  TICKET_SORT_FIELDS = ['created_at']
  TICKET_SORT_ORDER_FIELDS = ['desc']
  TICKET_VIEW_ONLY_TYPES = %w(count)
  TICKET_VIEW_SIDE_LOADING = %w(responder group requester ticket_status stats)
  TICKET_VIEW_PERMITTED_PARAMS = %i(board_id column_id query_hash order_by order_type include only workspace_id)
end
