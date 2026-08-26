# frozen_string_literal: true
module Board::ColumnUtil
  private

  def set_card_order(board, config_params)
    column = board.columns.find_by(column_id: config_params[:column_id])
    column.present? ? update_column(column, config_params) : add_column(board, config_params)
  end

  def add_column(board, config_params)
    config_params.delete(:last_loaded_entity)
    column = board.columns.new(config_params)
    column.save
    column
  end

  def update_column(column, config_params)
    column.card_order = build_order(column.card_order, config_params)
    column.save
    column
  end

  # Logic explained with an example below
  # Existing Order in DB: [1,2,3,4,5,6,7,8,9,10,11,12]
  # Filtered Order (Rendered in FE): [2,3,4,8,9,10] (2 pages rendered of each size 3) (Here 1,5,6,7 doesn't satisfy filter anymore)
  # In this case last_loaded_entity sent from FE is 10. So remove the existing elements present in DB till 10. We get [11, 12].
  # Append [11,12] to the card_order sent from FE. We get new order which can be stored in DB: [2,3,4,8,9,10] + [11,12] = [2,3,4,8,9,10,11,12]
  def build_order(current_order, config_params)
    last_load_index = current_order&.index(config_params[:last_loaded_entity])
    if last_load_index
      modified_order = current_order.drop(last_load_index + 1) - config_params[:card_order]
      config_params[:card_order] + modified_order
    else
      config_params[:card_order]
    end
  end
end
