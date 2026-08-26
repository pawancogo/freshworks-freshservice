# frozen_string_literal: true
class Ticket::BulkTicketActionsValidation < ApiValidation
  attr_accessor :ids, :group_id, :responder_id, :scenario_id, :disable_notification, :workspace_id, :requester_id

  validates :ids, required: true
  validates :ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, on: [:assign_multiple, :spam_multiple, :unspam_multiple, :close_multiple, :restore_multiple, :pick_up, :intelligent_assign_multiple]
  validates :group_id, :responder_id, custom_numericality: { only_integer: true, greater_than: 0 }, on: :assign_multiple

  validates :responder_id, required: true, on: :assign_multiple
  validates :disable_notification, data_type: { rules: 'Boolean' }, on: :close_multiple
  validates :scenario_id, custom_numericality: { only_integer: true, greater_than: 0, required: true }, on: :execute_scenario
  validates :workspace_id, presence: true, custom_numericality: { only_integer: true, greater_than: 0 }, on: :move_workspace
  validates_for_account :requester_id, presence: true, custom_numericality: { only_integer: true, greater_than: 0 }, mode: :msp, on: :move_workspace

  validate :check_tickets_count, unless: -> { errors[:ids].present? }

  def check_tickets_count
    bulk_action_limit = ::Ticket::ApiTicketConstants::BULK_ACTION_LIMIT
    @ids = @ids.split(',') unless @ids.is_a?(Array)
    return unless @ids.length > bulk_action_limit
    error_message = I18n.t('helpdesk.flash.enhanced_bulk_action_limit', count: bulk_action_limit)
    errors.add(:ids, error_message)
  end
end
