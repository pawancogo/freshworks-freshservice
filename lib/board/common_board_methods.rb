# frozen_string_literal: true
module Board::CommonBoardMethods
  include Board::Constants

  private

  # TODO: Make this a seperate API with pagination when supporting new column types.
  def get_column_mappings(board = @item)
    case board.model_class_name
    when 'Helpdesk::Ticket'
      { column_mappings: get_ticket_column_mappings(board.data[:column_type], board.data[:column_order]) }
    end
  end

  def get_ticket_column_mappings(column_type, order = [])
    ordered_list = generate_list(order) unless order.blank?
    case column_type
    when TICKET_COLUMN_NAME_VS_TYPE[:status]
      if ordered_list
        ordered_column_mappings(ordered_list)
      else
        Helpdesk::TicketStatus.statuses(Account.current).map { |status| { id: status[1], name: status[0] } }
      end
    end
  end

  def generate_list(order)
    # order is reversed as it is custom sorted in DESC order so that the results will have custom sorted items on top.
    order = order.reverse
    ordered_list = order.each_with_object(''.dup) do |id, list|
      list << "#{id},"
    end
    ordered_list.chomp(',')
  end

  def ordered_column_mappings(ordered_list)
    Helpdesk::TicketStatus.where(account_id: Account.current.id).visible.select(:status_id, :name).order(Arel.sql("FIELD(status_id, #{ActiveRecord::Base.send(:sanitize_sql_array, ordered_list)}) DESC")).order(:position).limit(MAPPINGS_LIMIT).map { |status| { id: status.status_id, name: Helpdesk::TicketStatus.translate_status_name(status) } }
  end

  def seed_default_board(default_board_name)
    Sharding.run_on_primary do
      params_hash = {
        filter_name: default_board_name,
        wf_model: DEFAULT_BOARDS_MODULE_MODEL[default_board_name],
        data_hash: DEFAULT_BOARDS_DATA_HASH[default_board_name],
      }
      board_filter_cond = DEFAULT_BOARDS_DATA_HASH[default_board_name].dup
      params_hash[:data_hash] = board_filter_cond.insert(0, {'condition' => 'workspace_id', 'operator' => 'is', 'value' => Workspace::GLOBAL_WORKSPACE_DISPLAY_ID })
      default_board = Board::DefaultTicketBoard.deserialize_from_params(params_hash)
      default_board.visibility = { visibility: Admin::UserAccess::VISIBILITY_KEYS_BY_TOKEN[:only_me], user_id: current_user.id }
      default_board.workspace_id = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      return unless default_board.save
      default_board
    end
  end
end
