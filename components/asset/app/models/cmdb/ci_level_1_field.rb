class Cmdb::CiLevel_1Field < ApplicationRecord

	include Itil::SaveModelChanges
	
	self.table_name = "cmdb_ci_level_1_fields"
	self.primary_key = :id
	handle_record_not_unique(index: 'index_cmdb_ci_level_1_fields_on_account_id_ref_id_string_ci_50', message: { item_id: :taken })
	handle_record_not_unique(index: 'index_cmdb_ci_level_1_fields_on_string_ci_51_account_id', message: { item_id: :taken })
	belongs_to_account
	belongs_to :config_item,:class_name => "Cmdb::ConfigItem"
	alias_attribute :hostname,:string_ci_50 # computer n subtree case
	before_save :set_cloud_discovery_lvl1_ref_id

	CLOUD_DISCOVERY_LVL1_CI_TYPES = %w(virtual_machine volume host cd_datacenter datastore cd_network resourcepool image load_balancer security_group public_ip_address network_interface vpc subnet cd_database key_pair object_storage key_vault subscription resource_group application_gateway).freeze
	CLOUD_DISCOVERY_LVL2_CI_TYPES = %w(aws_vm azure_vm aws_disk azure_disk vmware_vcenter_vm vmware_vcenter_disk vmware_vcenter_host vmware_vcenter_datacenter vmware_vcenter_datastore vmware_vcenter_network vmware_vcenter_resourcepool aws_image azure_image aws_lb azure_lb aws_security_group azure_security_group aws_public_ip_address azure_public_ip_address aws_network_interface azure_network_interface aws_vpc azure_vpc aws_subnet azure_subnet aws_rds vmware_vcenter_image aws_key_pair aws_s3_bucket azure_key_vault azure_subscription azure_resource_group azure_application_gateway).freeze
	CLOUD_DISCOVERY_LVL1_REF_ID = CLOUD_DISCOVERY_LVL1_CI_TYPES.map { |k| Cmdb::CmdbConstants::CLOUD_DISCOVERY_CI_TYPES[k.to_sym] if Cmdb::CmdbConstants::CLOUD_DISCOVERY_CI_TYPES.include?k.to_sym }
	CLOUD_DISCOVERY_LVL2_REF_ID = CLOUD_DISCOVERY_LVL2_CI_TYPES.map { |k| Cmdb::CmdbConstants::CLOUD_DISCOVERY_CI_TYPES[k.to_sym] if Cmdb::CmdbConstants::CLOUD_DISCOVERY_CI_TYPES.include?k.to_sym }

	def self.hostname_field
	  "cmdb_ci_level_1_fields.string_ci_50"
	end

  def self.cloud_item_id_table_column
    'cmdb_ci_level_1_fields.string_ci_50'
	end

	def self.compute_cloud_item_id_table_column
		'cmdb_ci_level_1_fields.string_ci_51'
	end

  def self.cloud_item_id_field
    :string_ci_50
	end

  def self.compute_item_id_field
    'string_ci_51'
  end

	def self.operating_system_field
	  :string_ci_01
	end

  def self.vm_os_name_field
    'string_ci_06'
  end

  def self.vm_state_field
    'string_ci_05'
	end

	def self.compute_provider_type_field
		'string_ci_56'
	end

	def set_cloud_discovery_lvl1_ref_id
		lvl1_ref_id = get_lvl1_ref_id
		if (CLOUD_DISCOVERY_LVL2_REF_ID.include?lvl1_ref_id) || (CLOUD_DISCOVERY_LVL1_REF_ID.include?lvl1_ref_id)
			self[:ref_id] = lvl1_ref_id
		else
			self[:ref_id] = nil
		end
	end

  def get_lvl1_ref_id
		return unless config_item.cloud? && config_item.ci_type.ancestry.present?
		lvl1_ci_type_id = config_item.ci_type.ancestry.split('/')
		lvl1_ref_id = config_item.ci_type.ref_id if lvl1_ci_type_id.size.eql?(1)
		lvl1_ref_id = Cmdb::CiType.find_from_cache({ id: lvl1_ci_type_id[1] }).ref_id if lvl1_ci_type_id.size >= 2
		lvl1_ref_id
	end
end
