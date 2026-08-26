# frozen_string_literal: true
class Board::TicketBoard < Board
  include VisibilityAttributesConcern
  include Helpdesk::TicketFilterConcern
  include Cache::Memcache::Board::TicketBoard

  def self.default_boards
    TicketConstants.default_boards
  end

  def self.deserialize_from_params(params)
    filter = Board::TicketBoard.new(params[:wf_model])
    filter.deserialize_from_params(params)
  end

  def deserialize_from_params(params)
    deserialize_board_params(params)
    super
  end

  def serialize_to_params(merge_params = {})
    params = super
    serialize_board_params(params)
  end

  def default_column_type
    Board::Constants::TICKET_COLUMN_NAME_VS_TYPE[:status]
  end

  def module_type
    Board::Constants::MODULE_NAME_VS_TYPE[:ticket]
  end
end
