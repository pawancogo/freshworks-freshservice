# frozen_string_literal: true
module Ams
  class ItilChangesValidation
    class BaseValidation < ApiValidation
      attr_reader :asset_ids, :device_ids, :resource_ids, :businessapp_ids

      before_validation :ensure_at_least_one_id_array_present, on: [:open_changes]

      validates :asset_ids, :device_ids, :resource_ids, :businessapp_ids, data_type: { rules: Array, allow_nil: false, allow_blank: false }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param } }, on: [:open_changes]

      private

      def ensure_at_least_one_id_array_present
        keys = %i[asset_ids device_ids resource_ids businessapp_ids]
        return unless keys.none? { |key| send(key).present? }
        errors.add(:base, 'At least one of asset_ids, device_ids, resource_ids, or businessapp_ids must be present and non-empty.')
      end
    end

    class OpenChange < BaseValidation
      # any OpenChange-specific validations or methods
      attr_reader :alert_occurrence_time
      validates :alert_occurrence_time, presence: true, on: [:open_changes]
      validates_with DateTimeValidator, attributes: [:alert_occurrence_time], only_date: false, on: [:open_changes]
    end

    ALLOWED_ACTIONS = {
      'open_changes' => Ams::ItilChangesValidation::OpenChange
    }.freeze

    def self.create(params)
      action_key = params[:action].to_s.downcase
      klass = ALLOWED_ACTIONS[action_key]
      return nil if klass.blank?
      klass.new(params)
    end
  end
end
