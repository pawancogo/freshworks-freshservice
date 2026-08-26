# frozen_string_literal: true
module Asset::CloudDiscoveryDataConstants
  include Cmdb::CmdbConstants
  include Cmdb::StaticDropDownField
  extend Asset::CloudDiscoveryLevel2AssetTypesConstants
  extend Asset::CloudDiscoveryLevel3AssetTypesConstants
  extend Asset::CloudDiscoveryLevel4AssetTypesConstants
  extend Asset::CloudDiscoveryLevel5AssetTypesConstants
  extend Asset::CloudDiscoveryGcpFieldsConstants
  extend Asset::CloudDiscoveryEksFieldsConstants
  extend Asset::CloudDiscoveryComputeFieldsConstants
  extend Asset::CloudDiscoveryPhase2FieldsConstants
  extend Asset::CloudDiscoveryPhase3FieldsConstants

  # These below methods are called from migration files
  # that are already present in the `850 and 855_ci_type_fields`
  # but will no longer be used. We are retaining them for
  # future reference in case they are needed.
  def self.cmdb_cd_v1_level3_data
    [
      { name: 'Default AWS VM', label: 'AWS VM', description: '', parent_name: 'Default Virtual Machine', ref_id: CI_TYPES[:aws_vm] },
      { name: 'Default Azure VM', label: 'Azure VM', description: '', parent_name: 'Default Virtual Machine', ref_id: CI_TYPES[:azure_vm]},
      { name: 'Default AWS Disk', label: 'AWS Disk', description: '', parent_name: 'Default Volume', ref_id: CI_TYPES[:aws_disk]},
      { name: 'Default Azure Disk', label: 'Azure Disk', description: '', parent_name: 'Default Volume', ref_id: CI_TYPES[:azure_disk]}
    ]
  end

  def self.cmdb_cd_v1_level2_data
    [
      { name: 'Default Virtual Machine', label: 'Virtual Machine', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:virtual_machine]},
      { name: 'Default Volume', label: 'Volume', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:volume]}
    ]
  end

  # rubocop:disable Metrics/MethodLength
  def self.cmdb_cd_v1_field_data
    v1_field_data = [
      # Volume Fields start here
      { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Volume', required: false, col_type: 'text' },
      { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Volume', required: false, col_type: 'text' },
      { name: 'Volume Type', label: 'Volume Type', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Volume', required: false, col_type: 'text' },
      { name: 'CD Volume Size', label: 'Size(GB)', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Default Volume', required: false, col_type: 'text' },
      { name: 'CD Volume State', label: 'State', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Default Volume', required: false, choices: [['In-use'], ['Available']] , col_type: 'dropdown' },
      { name: 'IOPS', label: 'IOPS', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_06', parent_name: 'Default Volume', required: false, col_type: 'text' },
      { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 7, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Volume', required: false, col_type: 'date' },
      # Volume Fields end here

      # Default AWS Disk Fields start here
      { name: 'Account ID', label: 'Account ID', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'bigint_ci_01', parent_name: 'Default AWS Disk', required: false, col_type: 'bigint' },
      { name: 'CD Encrypted', label: 'Encrypted', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default AWS Disk', required: false, col_type: 'checkbox' },
      { name: 'KMS Key ID', label: 'KMS Key ID', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Disk', required: false, col_type: 'text' },
      { name: 'Snapshot ID', label: 'Snapshot ID', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Disk', required: false, col_type: 'text' },
      { name: 'Multi Attach Enabled', label: 'Multi Attach Enabled', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_02', parent_name: 'Default AWS Disk', required: false, col_type: 'checkbox' },
      { name: 'Throughput', label: 'Throughput', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default AWS Disk', required: false, col_type: 'text' },
      # Default AWS Disk Fields end here

      # Azure Volume Fields start here
      { name: 'Resource URI', label: 'Resource URI', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'text_ci_01', parent_name: 'Default Azure Disk', required: false, col_type: 'text' },
      { name: 'Subscription ID', label: 'Subscription ID', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default Azure Disk', required: false, col_type: 'text' },
      { name: 'SKU Name', label: 'SKU Name', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure Disk', required: false, col_type: 'text' },
      { name: 'Disk MBps Read Write', label: 'Disk MBps Read Write', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure Disk', required: false, col_type: 'text' },
      { name: 'Max Shares', label: 'Max Shares', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure Disk', required: false, col_type: 'text' },
      { name: 'Disk Tier', label: 'Disk Tier', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default Azure Disk', required: false, col_type: 'text' }
    ]
    v1_field_data_basic_cloud_discovery = [
      # Cloud Fields
      { name: 'Region', label: 'Region', description: '', position: 3, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_01', parent_name: 'Cloud', required: false, field_options: {'static_choices' => true}, col_type: 'dropdown' },
      { name: 'CD Availability Zone', label: 'Availability Zone', description: '', position: 4, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_02', parent_name: 'Cloud', required: false, field_options: {'static_choices' => true}, col_type: 'dropdown' },
      { name: 'Provider Type', label: 'Provider', description: '', position: 5, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_03', parent_name: 'Cloud', required: false, field_options: {'static_choices' => true}, col_type: 'dropdown' },
      # VM Fields start here
      { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
      { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
      { name: 'CD Instance Type', label: 'Instance Type', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Virtual Machine', required: false, field_options: {'static_choices' => true}, col_type: 'dropdown' },
      { name: 'Private Address', label: 'Private Address', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
      { name: 'Public Address', label: 'Public Address', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
      { name: 'VM State', label: 'State', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Default Virtual Machine', required: false, choices: [['Pending'], ['Running'], ['Stopped'], ['Suspended'], ['Unknown']] , col_type: 'dropdown' },
      { name: 'OS Name', label: 'OS Name', description: '', position: 7, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_06', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
      # VM Fields end here

      # AWS EC2 Fields start here
      { name: 'Account ID', label: 'Account ID', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'bigint_ci_02', parent_name: 'Default AWS VM', required: false, col_type: 'bigint' },
      { name: 'CD Instance ID', label: 'Instance ID', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_13', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'AMI Launch Index', label: 'AMI Launch Index', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'Default AWS VM', required: false, col_type: 'integer' },
      { name: 'Image ID', label: 'Image ID', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'Key Name', label: 'Key Name', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'Launch Time', label: 'Launch Time', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default AWS VM', required: false, col_type: 'date' },
      { name: 'Monitoring State', label: 'Monitoring State', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS VM', required: false, choices: [['disabled'], ['pending'], ['enabled'], ['disabling']], col_type: 'dropdown' },
      { name: 'Platform', label: 'Platform', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS VM', required: false, choices: [['windows']], col_type: 'dropdown' },
      { name: 'Private DNS Name', label: 'Private DNS Name', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'Public DNS Name', label: 'Public DNS Name', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'Subnet ID', label: 'Subnet ID', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'VPC ID', label: 'VPC ID', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'EBS Optimized', label: 'EBS Optimized', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default AWS VM', required: false, col_type: 'checkbox' },
      { name: 'Hypervisor', label: 'Hypervisor', description: '', position: 14, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'IAM Instance Profile', label: 'IAM Instance Profile', description: '', position: 15, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_10', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      { name: 'Instance Lifecycle', label: 'Instance Lifecycle', description: '', position: 16, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_11', parent_name: 'Default AWS VM', required: false, choices: [['spot'], ['scheduled'], ['normal']] , col_type: 'dropdown' },
      { name: 'Security Groups', label: 'Security Groups', description: '', position: 17, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_12', parent_name: 'Default AWS VM', required: false, col_type: 'text' },
      # AWS EC2 Fields end here

      # Default Azure VM Fields start here
      { name: 'Resource URI', label: 'Resource URI', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'text_ci_01', parent_name: 'Default Azure VM', required: false, col_type: 'text' },
      { name: 'Subscription ID', label: 'Subscription ID', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure VM', required: false, col_type: 'text' },
      { name: 'Publisher', label: 'Publisher', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure VM', required: false, col_type: 'text' },
      { name: 'Offer', label: 'Offer', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure VM', required: false, col_type: 'text' },
      { name: 'SKU', label: 'SKU', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure VM', required: false, col_type: 'text' },
      { name: 'OS Disk Name', label: 'OS Disk Name', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure VM', required: false, col_type: 'text' },
      { name: 'Computer Name', label: 'Computer Name', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default Azure VM', required: false, col_type: 'text' },
      # Default Azure VM Fields ends here
      #  GCP VM Fields start here
      # { name: 'CPU Platform', label: 'CPU Platform', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'GCP VM', required: false, col_type: 'text' },
      # { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'GCP VM', required: false, col_type: 'text' },
      # { name: 'Deletion Protection', label: 'Deletion Protection', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'GCP VM', required: false, col_type: 'text' },
      # { name: 'Machine Type', label: 'Machine Type', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'GCP VM', required: false, col_type: 'text' },
      # { name: 'Network Interfaces Name', label: 'Network Interfaces Name', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'GCP VM', required: false, col_type: 'text' },
      # { name: 'Service Accounts Email', label: 'Service Accounts Email', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'GCP VM', required: false, col_type: 'text' },
      # GCP VM Fields ends here
    ]
    Account.current.advanced_cloud_hierarchy_migration? ? v1_field_data : v1_field_data.concat(v1_field_data_basic_cloud_discovery)
  end

  def self.cmdb_cd_v2_level2_data
    [
      { name: 'Default Host', label: 'Host', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:host]}
    ]
  end

  def self.cmdb_cd_v2_level3_data
    [
      { name: 'Default VMware VCenter Host', label: 'VMware VCenter Host', description: '', parent_name: 'Default Host', ref_id: CI_TYPES[:vmware_vcenter_host]},
      { name: 'Default VMware VCenter VM', label: 'VMware VCenter VM', description: '', parent_name: 'Default Virtual Machine', ref_id: CI_TYPES[:vmware_vcenter_vm]},
      { name: 'Default VMware VCenter Disk', label: 'VMware VCenter Disk', description: '', parent_name: 'Default Volume', ref_id: CI_TYPES[:vmware_vcenter_disk]}
    ]
  end

  def self.cmdb_cd_v2_field_data
    v2_field_data = [
      # VMware VCenter Disk Fields start here
      {name: 'Datacenter', label: 'Datacenter', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text'},
      {name: 'Cluster', label: 'Cluster', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text'},
      {name: 'File Name', label: 'File Name', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text'},
      {name: 'CD Status', label: 'Status', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text'},
      {name: 'vDisk Id', label: 'vDiskId', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text'},
      {name: 'Key', label: 'Key', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'integer'},
      {name: 'Unit Number', label: 'Unit Number', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'integer'}
    # VMware VCenter Disk Fields end here
    ]
    v2_field_data_basic_cloud_discovery = [
      # Host Fields start here
      {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Host', required: false, col_type: 'text'},
      {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Host', required: false, col_type: 'text'},
      {name: 'Memory Size', label: 'Memory Size(GB)', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'decimal_ci_01', parent_name: 'Default Host', required: false, col_type: 'number'},
      {name: 'CPU Core Count', label: 'CPU Core Count', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_01', parent_name: 'Default Host', required: false, col_type: 'integer'},
      {name: 'Total Disk Size', label: 'Total Disk Size(GB)', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_02', parent_name: 'Default Host', required: false, col_type: 'integer'},
      {name: 'State', label: 'State', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Host', required: false, choices: [['Powered Off'], ['Powered On'], ['Stand By'], ['Unknown']], col_type: 'dropdown'},
      {name: 'IP Address', label: 'IP Address', description: '', position: 7, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Host', required: false, col_type: 'text'},
      {name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 8, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Host', required: false, col_type: 'date'},
      # Host Fields end here

      # VMware VCenter Host fields start here
      {name: 'DNS Name', label: 'DNS Name', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Datacenter', label: 'Datacenter', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Cluster', label: 'Cluster', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Resource Group', label: 'Resource Group', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Folder', label: 'Folder', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Datastore', label: 'Datastore', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Hypervisor', label: 'Hypervisor', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Connection State', label: 'Connection State', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default VMware VCenter Host', required: false, choices: [['Connected'], ['Disconnected'], ['Not Responding']], col_type: 'dropdown'},
      {name: 'CPU Speed', label: 'CPU Speed(GHz)', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'number'},
      {name: 'OS Type', label: 'OS Type', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Bios UUID', label: 'Bios UUID', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_10', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Moid', label: 'MoRef ID', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_11', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Instance UUID', label: 'Instance UUID', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_12', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'CD Serial Number', label: 'Serial Number', description: '', position: 14, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_13', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Product Line ID', label: 'Product Line ID', description: '', position: 15, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_14', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      {name: 'Hardware Vendor', label: 'Hardware Vendor', description: '', position: 16, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_15', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
      # VMware VCenter Host fields end here

      # VMware VCenter VM Fields start here
      {name: 'Hostname', label: 'Hostname', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Datacenter', label: 'Datacenter', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Cluster', label: 'Cluster', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Resource group', label: 'Resource group', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Folder', label: 'Folder', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Datastore', label: 'Datastore', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Num of CPU', label: 'Number of CPU', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'integer'},
      {name: 'Memory Size', label: 'Memory Size(GB)', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'number'},
      {name: 'Bios UUID', label: 'Bios UUID', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Moid', label: 'Moref ID', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Instance UUID', label: 'Instance UUID', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'VCenter Instance UUID', label: 'VCenter Instance UUID', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_10', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Firmware', label: 'Firmware', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_11', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Guest Full Name', label: 'Guest Full Name', description: '', position: 14, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_12', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Version', label: 'Version', description: '', position: 15, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_13', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
      {name: 'Template', label: 'Template', description: '', position: 16, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'checkbox'},
      # VMware VCenter VM Fields end here
    ]
    Account.current.advanced_cloud_hierarchy_migration? ? v2_field_data : v2_field_data.concat(v2_field_data_basic_cloud_discovery)
  end

  def self.cmdb_cd_v2_relation_types
    [
      { forward_relationship: 'Has Registered', backward_relationship: 'Is Registered On', upstream_impact: true, downstream_impact: false }
    ]
  end

  def self.cmdb_cd_relation_types
    [
      { forward_relationship: 'Has', backward_relationship: 'Is Attached To', upstream_impact: true, downstream_impact: false }
    ]
  end

  def self.cmdb_cd_v4_relation_types
    [
      { forward_relationship: 'Provisioned From', backward_relationship: 'Provisioned', upstream_impact: true, downstream_impact: false },
      { forward_relationship: 'Routes Traffic', backward_relationship: 'Receives Traffic', upstream_impact: true, downstream_impact: false }
    ]

  end

  def self.cmdb_cd_v3_relation_types
    [
      { forward_relationship: 'Contains', backward_relationship: 'Contained By', upstream_impact: true, downstream_impact: false },
      { forward_relationship: 'Used By', backward_relationship: 'Uses', upstream_impact: true, downstream_impact: false },
      { forward_relationship: 'Provides storage for', backward_relationship: 'Stored on', upstream_impact: true, downstream_impact: false },
      { forward_relationship: 'Provides', backward_relationship: 'Provided By', upstream_impact: true, downstream_impact: false },
      { forward_relationship: 'Connects', backward_relationship: 'Connected By', upstream_impact: true, downstream_impact: false },
      { forward_relationship: 'Defines Resources for', backward_relationship: 'Gets Resources from', upstream_impact: true, downstream_impact: false }
    ]
  end
  # rubocop:enable Metrics/MethodLength
end
