# frozen_string_literal: true
class Board::TicketViewValidation < FilterValidation
  attr_accessor :column_id, :query_hash, :order_by, :order_type, :include, :include_array, :only

  validates :column_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :query_hash, data_type: { rules: String }
  validates :order_by, data_type: { rules: String }, custom_inclusion: { in: Board::Constants::TICKET_SORT_FIELDS }
  validates :order_type, data_type: { rules: String }, custom_inclusion: { in: Board::Constants::TICKET_SORT_ORDER_FIELDS }
  validates :include, data_type: { rules: String }
  validate :validate_include, if: -> { errors[:include].blank? && include }
  validates :only, data_type: { rules: String }, custom_inclusion: { in: Board::Constants::TICKET_VIEW_ONLY_TYPES }


  def validate_include
    valid_includes = Board::Constants::TICKET_VIEW_SIDE_LOADING
    valid_includes |= %w(workspace) if Workspace.multi_workspace_mode?
    @include_array = include.split(',').map!(&:strip)
    invalid_includes = (@include_array - valid_includes) if @include_array.present?
    return unless invalid_includes.present?
    errors.add(:include, :not_included, list: valid_includes.join(', '))
  end
end
