# frozen_string_literal: true

class UserDelegationValidator < ApiValidation
  attr_accessor :delegatee_id, :start_date, :end_date, :notes, :user_id, :action

  NOTES_MAX_LENGTH = 65535

  validates :delegatee_id, custom_numericality: { only_integer: true, greater_than: 0 },
            required: { allow_nil: false, message: :missing_field }, if: -> { action == :create }
  validates :user_id, custom_numericality: { only_integer: true, greater_than: 0 },
            required: { allow_nil: false, message: :missing_field }
  validates :notes, data_type: { rules: String }, custom_length: { maximum: NOTES_MAX_LENGTH }, allow_nil: true
  validates :start_date, date_time: true, required: { allow_nil: false, message: :missing_field }, if: -> { action == :create }
  validates :end_date, date_time: true, allow_nil: true

  validate :verify_start_date_not_in_past, if: -> { action == :create && errors.blank? }
  validate :verify_user_id_is_self, if: -> { action == :create && errors.blank? }

  private

  def verify_start_date_not_in_past
    parsed_start_date = Time.zone.parse(start_date)
    errors.add(:start_date, :cannot_be_in_past) if parsed_start_date < Time.zone.now
  end

  def verify_user_id_is_self
    errors.add(:user_id, :cannot_delegate_to_self) if user_id == delegatee_id
  end
end
