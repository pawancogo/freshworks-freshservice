# frozen_string_literal: true
class Billing::Ubx::SubscriptionChange::NonRecurring::AddonValidation < Billing::Ubx::SubscriptionValidation
  attr_reader :organisation_id, :quantity, :addon_id, :online, :currency

  validates :organisation_id, data_type: {rules: Integer }, required: { allow_nil: false, message: :missing_field}, presence: true
  validates :quantity, data_type: {rules: Integer }, required: { allow_nil: false, message: :missing_field}, presence: true
  validates :addon_id, data_type: {rules: String }, required: { allow_nil: false, message: :missing_field}, presence: true
  validates :online, required: true, data_type: { rules: 'Boolean', allow_nil: false}
  validates :currency, data_type: {rules: String }, required: { allow_nil: false, message: :missing_field}, presence: true

  validate :restrict_msp, if: :validate?

  validate :validate_auto_addon_params, if: :connector_app_addon?

  def addon_id
    params.fetch(:addon_id, nil)
  end

  private

  def offline_customer?
    params[:online] == false
  end

  def validate?
    !ignore_fs_validation?
  end

  def skip_validation?
    params.dig(:product_misc, :skip_validation)
  end

  def skip_offline_validation?
    params.dig(:product_misc, :skip_offline_validation)
  end

  def connector_app_addon?
    addon_id&.include?(Ubx::Constants::NON_RECURRING_ADDONS[:connector_apps])
  end

  def validate_auto_addon_params
    quantity = params[:auto_recharge_value].presence || params[:quantity]
    auto_recharge_enabled = (params[:autorecharge_enabled].nil? && offline_customer?) ? true : params[:autorecharge_enabled]
    valid_pack = quantity.is_a?(Integer) && AddonConfigConstants::VALID_PACKS.include?(quantity)
    recharge_valid = auto_recharge_enabled ? (valid_pack && quantity > 0) : quantity.eql?(0)
    errors.add(:base, 'Invalid Quantity') unless recharge_valid
  end
end
