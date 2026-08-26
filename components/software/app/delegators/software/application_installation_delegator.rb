# frozen_string_literal: true
class Software::ApplicationInstallationDelegator < BaseDelegator
  attr_reader :asset

  validate :validate_asset
  validate :validate_application_type, if: -> { !RequestStore.read(:channel_api) }

  def initialize(record, application_type)
    @current_account = Account.current
    @current_user = User.current
    @application_type = application_type
    super(record)
  end

  def validate_asset
    @asset = @current_account.config_items.active.permissible(@current_user).find_by(display_id: self[:config_item_id])
    if @asset.present?
      return if software_supported_asset_type?
      errors.add(:config_item_id, :invalid_asset_type_for_software, invalid_asset_id: self[:config_item_id])
    else
      errors.add(:config_item_id, :inaccessible_or_invalid_asset)
    end
  end

  def software_supported_asset_type?
    @asset.is_computer? || @asset.is_virtual_machine? || ( @current_account.cloud_host_software? && @asset.is_host? )
  end

  def validate_application_type
    return true unless @application_type == Cmdb::Application::APP_TYPES.key(:saas)
    errors.add(:application_type, :invalid_application_type)
    false
  end
end
