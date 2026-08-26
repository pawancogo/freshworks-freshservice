# frozen_string_literal: true
module Change
  class ApprovalDelegator < BaseDelegator
    validate :validate_change_freeze

    private

    def validate_change_freeze
      return unless approval_locked?
      field_name = Itil::ChangeConstants::APPROVAL_FREEZE_CONFIG[:new_approval][0]
      errors.add(:cab_approval, message: I18n.t('change_lifecycle.frozen_field_error',  field: I18n.t(field_name) ), code: :violated_change_lifecycle)
    end
  end
end
