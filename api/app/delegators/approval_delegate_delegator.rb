# frozen_string_literal: true
class ApprovalDelegateDelegator < ApiValidation
  attr_accessor :delegatee_id, :start_date, :end_date, :notes, :user_id

  validates :delegatee_id, custom_numericality: { only_integer: true, greater_than: 0 }, required: { allow_nil: false, message: :missing_field}
  validate :verify_delegatee, if: -> { errors[:delegatee_id].blank? && delegatee_id }
  validates :notes, data_type: { rules: String }, allow_nil: true
  validates :start_date, date_time: true, required: { allow_nil: false, message: :missing_field}
  validates :end_date, date_time: true, allow_nil: true
  validate :verify_start_date_end_date, if: -> { errors[:start_date].blank? && errors[:end_date].blank? && end_date.present? }

  def as_hash
    {
      delegatee_id: delegatee_id,
      start_date: start_date,
      end_date: end_date,
      notes: notes,
      user_id: user_id
    }
  end

  private

  def verify_delegatee
    delegatee = ::Account.current.users.find_by(id: delegatee_id)
    return unless delegatee.nil?
    errors.add(:delegatee_id, :delegatee_not_found)
  end

  def verify_start_date_end_date

    return unless start_date > end_date
    errors.add(:end_date, :start_date_greater)

  end
end
