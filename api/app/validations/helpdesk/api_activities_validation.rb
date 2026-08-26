# frozen_string_literal: true
module Helpdesk
  class ApiActivitiesValidation < FilterValidation
    attr_accessor :since_id, :before_id

    validates :before_id, :since_id, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
    validate :since_id_or_before_id

    def since_id_or_before_id
      errors.add(:since_id_or_before_id, I18n.t('validation.invalid_since_before_id')) if since_id.present? && before_id.present?
    end
  end
end
