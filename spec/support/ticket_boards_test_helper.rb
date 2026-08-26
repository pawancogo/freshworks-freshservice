# frozen_string_literal: true
require "#{Rails.root}/spec/support/ticket_helper.rb"
module Board::TicketBoardsTestHelper
  include TicketHelper

  DEFAULT_BOARD_QUERY_HASH = {
    'my_board' => [{condition: 'workspace_id', operator: 'is', type: 'default', value: 1}, {condition: 'responder_id', operator: 'is_in', value: ['-1', '0'], type: 'default'}, {condition: 'created_at', operator: 'is_greater_than', value: 'six_months', type: 'default'}]
  }

  def create_ticket_board(options = {})
    params = {
      filter_name: "Sample Ticket Board #{Time.now}",
      data_hash: options[:query_hash] || get_ticket_board_params[:query_hash],
      wf_model: 'Helpdesk::Ticket',
      column_order: options[:column_order] || [],
      wip_limit: options[:wip_limit] || [],
      workspace_id: Workspace.primary_workspace_display_id
    }
    board = Board::TicketBoard.deserialize_from_params(params)
    board.visibility = {
      visibility: options[:visibility] || Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
      user_id: options[:user_id] || @agent.id,
      group_id: nil
    }
    board.save
    board
  end

  def ticket_board_pattern(board:, meta: false)
    result_hash = get_presentable_query_hash(board)
    board_data = {
        id: board.id,
        name: board.name,
        created_at: board.created_at,
        updated_at: board.updated_at,
        module_type: board.module_type,
        default: false,
        editable: board.can_manage?(User.current),
        visibility: board.accessible.visibility,
        user_id: board.accessible.user_id,
        group_id: board.accessible.group_id,
        query_hash: result_hash[:query_hash],
        order_by: board.data[:wf_order],
        order_type: board.data[:wf_order_type],
        column_type: board.data[:column_type],
        wip_limit: board.data[:wip_limit],
        column_order: board.data[:column_order],
        custom_sort: board.custom_sort
    }
    board_data[:meta] = (result_hash[:meta].blank? ? get_column_mappings(board) : get_column_mappings(board).merge(result_hash[:meta])) if meta
    board_data[:workspace_id] = board.workspace_id
    { board: board_data }
  end

  def get_presentable_query_hash(filter)
    ::Ticket::TicketFilterQueryHash.new(filter.data[:data_hash].map{ |h| h.with_indifferent_access }).to_json
  end

  def get_db_ticket_board_names(user)
    db_board_names = Board::TicketBoard.my_ticket_boards(user).map { |board| board.name }
    default_board_names = ['My Board']
    db_board_names.concat(default_board_names)
  end

  def get_ticket_board_params
    {
        name: "Sample Ticket Board #{Time.now}",
        query_hash: [
            {condition: "responder_id", operator: "is_in", type: "default", value: ["1","2","3","4","5"]}.stringify_keys,
            {condition: "created_at", operator: "is_greater_than", type: "default", value: "six_months"}.stringify_keys,
            {condition: "ticket_type", operator: "is_in", type: "default", value: ["Incident"]}.stringify_keys
        ],
        visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me],
        wip_limit: [{column_id: 2, limit: 10}, {column_id: 4, limit: 20}],
        column_order: [2, 4, 1, 3],
        workspace_id: Workspace.primary_workspace_display_id
    }
  end

  def get_column_config_params(board, params = {})
    {
        id: board.id,
        column_id: params[:column_id] || @account.ticket_statuses.sample.status_id,
        last_loaded_entity: params[:last_loaded_entity] || @account.tickets.sample.display_id,
        card_order: params[:card_order] || @account.tickets.select(:display_id).limit(30).map { |t| t.display_id }
    }
  end

  def seed_default_ticket_board(default_board_name)
    params_hash = {
      filter_name: default_board_name,
      wf_model: Board::DefaultTicketBoard,
      data_hash: Board::Constants::DEFAULT_BOARDS_DATA_HASH[default_board_name],
    }
    default_board = Board::DefaultTicketBoard.deserialize_from_params(params_hash)
    default_board.visibility = { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user_id: User.current.id }
    return unless default_board.save
    default_board
  end

  def default_board_initial_column_config
    {
      wip_limit: [],
      column_order: [],
      custom_sort: false
    }.deep_symbolize_keys
  end

  def destroy_default_board(default_board_name)
    board = @agent.agent.default_boards.find_by(name: default_board_name)
    board.delete if board
  end
end
