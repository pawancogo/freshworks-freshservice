# frozen_string_literal: true
class Board::Column < ApplicationRecord
  self.table_name = 'board_columns'
  self.primary_key = :id

  serialize :card_order

  belongs_to_account
  belongs_to :board

  validates_presence_of :column_id, :account_id
  handle_record_not_unique(index: 'index_board_columns_on_account_id_board_id_and_column_id', message: { column: :taken })
end
