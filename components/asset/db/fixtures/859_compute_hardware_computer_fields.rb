# frozen_string_literal: true

account = Account.current

def self.cmdb_cloud_field_data(max_position_hardware, max_position_computer)
  Asset::CloudDiscoveryDataConstants.cmdb_hardware_and_computer_fields(max_position_hardware, max_position_computer, Account.current.itam_dynamic_dropdown?)
end

unless account.cloned_account?
  hardware_ci_type_id = Cmdb::CiType.hardware.id
  computer_ci_type_id = Cmdb::CiType.computer.id
  ActiveRecord::Base.transaction do
    # Incrementing the position of hardware ci type by 3 as we wants type, physical and virtual subtype at the top.
    Cmdb::CiTypeField.update_position(hardware_ci_type_id, Cmdb::CmdbConstants::POSITION_INCREMENT_FOR_HARDWARE_CI_TYPE)
    # Calculate max positions for hardware and computer, with fallback values if none exist
    max_position_hardware = Cmdb::CiTypeField.where(ci_type_id: hardware_ci_type_id).maximum(:position) || Cmdb::CmdbConstants::DEFAULT_FIXTURE_HARDWARE_ASSET_TYPE_MAX_POSITION
    max_position_computer = Cmdb::CiTypeField.where(ci_type_id: computer_ci_type_id).maximum(:position) || Cmdb::CmdbConstants::DEFAULT_FIXTURE_COMPUTER_ASSET_TYPE_MAX_POSITION
    # Assigning the max position to cloud fields
    cloud_field_data = cmdb_cloud_field_data(max_position_hardware, max_position_computer)
    parent_types = types_hash(cloud_field_data, account)
    AssetTypeFieldsUtil.seed_ci_fields(cloud_field_data, parent_types, account)
  end
end
