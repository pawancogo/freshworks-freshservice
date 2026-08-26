# frozen_string_literal: true
module Itil
  class ApprovalGroupValidation < ApiValidation
    attr_reader :email_content, :notified_to, :approval_type, :action, :name, :approver_ids, :approval_status

    validates :name, presence: true, if: -> { validation_context == :create }
    validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
    validates :email_content, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT, minimum: 1, message: :too_long_too_short }

    # private api validations
    validates :notified_to, :approval_type, :email_content, required: true, if: -> { private_api? && validation_context == :create }
    validates :notified_to, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { private_api? }
    validates :approval_type, custom_inclusion: { in: Itil::Approval::APPROVAL_TYPES_BY_KEY.keys }

    # public api validations
    validate :restrict_multi_operation, if: -> { !private_api? && validation_context == :update }
    validates :approver_ids, :approval_type, presence: true, if: -> { !private_api? && validation_context == :create }
    validates :approver_ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { !private_api? }
    validates :approval_status, data_type: { rules: Integer }, custom_inclusion: { in: [Itil::Approval::APPROVAL_TOKEN_BY_KEY.keys[3]] }, if: -> { !private_api? }


    private

    def restrict_multi_operation
      return if approval_status.blank?

      conflicting_attributes = [name, approver_ids, approval_type, email_content]
      return if conflicting_attributes.all?(&:blank?)

      errors.add(:approval_status, 'Approval group status cannot be updated along with other attributes', error_code: :invalid_argument)
    end
  end
end
