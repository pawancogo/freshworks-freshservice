# frozen_string_literal: true
class AddonConfiguration < ApplicationRecord
  include AddonConfigConstants
  include Billing::Helper::AddonConfigurationsHelper
  before_save :reset_recharge_quantity, if: :auto_recharge_enabled_changed?
  validate :validate_misc, if: :config_changed?

  self.primary_key = :id
  self.table_name = 'addon_configurations'

  belongs_to_account

  MISC_ATTRIBUTES = [:quantity, :last_updated_at, :status]

  scope :non_recurring_addon_config, ->(type) {
    where(non_recurring_addon: type)
  }

  scope :connector_app_config, -> {
    where(non_recurring_addon: NON_RECURRING_ADDONS[:connector_app_tasks])
  }

  private

  def validate_misc
    current_config = config&.last
    current_config&.each do |key, _|
      errors.add(:base, 'Addon Misc Validation Failed') unless MISC_ATTRIBUTES.include?(key.to_sym)
    end
  end

  def reset_recharge_quantity
    self.recharge_quantity = 0 unless auto_recharge_enabled
  end
end
