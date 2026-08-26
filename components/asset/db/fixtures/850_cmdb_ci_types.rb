account = Account.current
include Cmdb::CmdbConstants

def self.cmdb_ci_type_data
  [
    { :name => "Services", :description => "", :parent_name => nil, :ref_id => CI_TYPES[:services] },
    { :name => "Cloud", :description => "", :parent_name => nil, :ref_id => CI_TYPES[:cloud]},
    { :name => "Hardware", :description => "", :parent_name => nil, :ref_id => CI_TYPES[:hardware]},
    { :name => "Consumable", :description => "", :parent_name => nil, :ref_id => CI_TYPES[:consumable]},
    { :name => "Network", :description => "", :parent_name => nil, :ref_id => CI_TYPES[:network]},
    { :name => "Document", :description => "", :parent_name => nil, :ref_id => CI_TYPES[:document]},
    { :name => "Others", :description => "", :parent_name => nil, :ref_id => CI_TYPES[:others]}
  ]
end

def self.cmdb_ci_type_level2_data
  l2_data = [
      { :name => "Computer", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:computer]},
      { :name => "Storage", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:storage]},
      { :name => "DataCenter", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:datacenter]},
      { :name => "Mobile Devices", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:mobile_devices]},
      { :name => "Monitor", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:monitor]},
      { :name => "Printer", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:printer]},
      { :name => "Projector", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:projector]},
      { :name => "Scanner", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:scanner]},
      { :name => "Router", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:router]},
      { :name => "Switch", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:switch]},
      { :name => "Access Point", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:access_point]},
      { :name => "Firewall", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:firewall]},
      { :name => "Other Devices", :description => "", :parent_name => "Hardware", :ref_id => CI_TYPES[:other_devices]},
      { :name => "Business Service", :description => "", :parent_name => "Services", :ref_id => CI_TYPES[:business_service]},
      { :name => "IT Service", :description => "", :parent_name => "Services", :ref_id => CI_TYPES[:it_service]},
      { name: 'Default Volume', label: 'Volume', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:volume]},
    ]
  l2_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_v4_level2_data)
  l2_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_v3_level2_data)
  l2_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_aws_level2_data)
  l2_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_azure_level2_data)
  l2_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_kubernetes_level2_data)
  basic_cloud_discovery = [
    { name: 'Default Virtual Machine', label: 'Virtual Machine-deprecated', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:virtual_machine]},
    { name: 'Default Host', label: 'Host-deprecated', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:host]},
  ]
  l2_data.concat(basic_cloud_discovery) unless Account.current.advanced_cloud_hierarchy_migration?
  l2_data
end

def self.cmdb_ci_type_level3_data
  l3_data = [
      { :name => "Desktop", :description => "", :parent_name => "Computer", :ref_id => CI_TYPES[:desktop]},
      { :name => "Laptop", :description => "", :parent_name => "Computer", :ref_id => CI_TYPES[:laptop]},
      { :name => "Server", :description => "", :parent_name => "Computer", :ref_id => CI_TYPES[:server]},
      { :name => "Disk", :description => "", :parent_name => "Storage", :ref_id => CI_TYPES[:disk]},
      { :name => "Rack", :description => "", :parent_name => "DataCenter", :ref_id => CI_TYPES[:rack]},
      { :name => "UPS", :description => "", :parent_name => "DataCenter", :ref_id => CI_TYPES[:ups]},
      { :name => "Mobile", :description => "", :parent_name => "Mobile Devices", :ref_id => CI_TYPES[:mobile]},
      { :name => "Tablet", :description => "", :parent_name => "Mobile Devices", :ref_id => CI_TYPES[:tablet]},
      { :name => "Sales Service", :description => "", :parent_name => "Business Service", :ref_id => CI_TYPES[:sales_service]},
      { :name => "Support Service", :description => "", :parent_name => "Business Service", :ref_id => CI_TYPES[:support_service]},
      { :name => "Email Service", :description => "", :parent_name => "IT Service", :ref_id => CI_TYPES[:email_service]},
      { :name => "Backup Service", :description => "", :parent_name => "IT Service", :ref_id => CI_TYPES[:backup_service]},
      { :name => "Hosting Service", :description => "", :parent_name => "IT Service", :ref_id => CI_TYPES[:hosting_service]},
      { name: "SNMP", description: "", parent_name: "Other Devices", ref_id: CI_TYPES[:snmp]},
      { name: 'Default AWS Disk', label: 'AWS Disk', description: '', parent_name: 'Default Volume', ref_id: CI_TYPES[:aws_disk]},
      { name: 'Default Azure Disk', label: 'Azure Disk', description: '', parent_name: 'Default Volume', ref_id: CI_TYPES[:azure_disk]},
      { name: 'Default VMware VCenter Disk', label: 'VMware VCenter Disk', description: '', parent_name: 'Default Volume', ref_id: CI_TYPES[:vmware_vcenter_disk]}
  ]
  l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_v4_level3_data)
  l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_v3_level3_data)
  l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_vmware_image_level3_data)
  l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_aws_level3_data)
  l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_azure_level3_data)
  l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_gcp_level3_data)
  l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_level3_data)

  basic_cloud_discovery = [
     { name: 'Default AWS VM', label: 'AWS VM-deprecated', description: '', parent_name: 'Default Virtual Machine', ref_id: CI_TYPES[:aws_vm] },
     { name: 'Default Azure VM', label: 'Azure VM-deprecated', description: '', parent_name: 'Default Virtual Machine', ref_id: CI_TYPES[:azure_vm]},
     { name: 'Default VMware VCenter Host', label: 'VMware VCenter Host-deprecated', description: '', parent_name: 'Default Host', ref_id: CI_TYPES[:vmware_vcenter_host]},
     { name: 'Default VMware VCenter VM', label: 'VMware VCenter VM-deprecated', description: '', parent_name: 'Default Virtual Machine', ref_id: CI_TYPES[:vmware_vcenter_vm]},
  ]
  if Account.current.advanced_cloud_hierarchy_migration?
    l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level3)
  else
    l3_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level3)
    l3_data.concat(basic_cloud_discovery)
  end
  l3_data
end

def self.cmdb_ci_type_level4_data
  l4_data = [
    { name: 'Unix Server', description: '', parent_name: 'Server', ref_id: CI_TYPES[:unix_server]},
    { name: 'Aix Server', description: '', parent_name: 'Server', ref_id: CI_TYPES[:aix_server]},
    { name: 'Solaris Server', description: '', parent_name: 'Server', ref_id: CI_TYPES[:solaris_server]},
    { name: 'VMware Server', description: '', parent_name: 'Server', ref_id: CI_TYPES[:vmware_server]},
    { name: 'Windows Server', label: 'Windows Server', description: '', parent_name: 'Server', ref_id: CI_TYPES[:windows_server]},
  ]
  l4_data.concat(Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level4)
  l4_data
end

def self.cmdb_ci_type_level5_data
  Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level5
end

def self.get_ancestry(ci_type)
  return nil unless ci_type # Return nil for root level

  var = ci_type.id.to_s
  if !ci_type.is_root?
    var = "#{get_ancestry(ci_type.parent)}/#{var}"
  end
  var
end

def self.ci_name(name, account_id)
  "#{name.gsub(/\s/, '_').downcase}_#{account_id}"
end

def self.types_hash mapping_arr, account, key = :parent_name
  parent_type_names = mapping_arr.map {|h| ci_name(h[key], account.id)}.uniq
  parent_types = account.ci_types.where(name: parent_type_names)
  parent_types_hash = parent_types.inject({}) do |types_hash, type|
    types_hash[type.name] = type
    types_hash
  end
  parent_types_hash
end

def self.seed_ci_types(level_data, account, level_depth, parent_types = nil)
  Cmdb::CiType.seed_many(:account_id, :name,
                         level_data.map do |f|
                           parent_ci_name = ci_name(f[:parent_name], account.id) if parent_types
                           ci_type = parent_types[parent_ci_name] if parent_types
                           {
                             account_id: account.id,
                             description: f[:description],
                             name: ci_name(f[:name], account.id),
                             label: f[:label] || f[:name],
                             is_default: 1,
                             parent_ci_type: ci_type&.id,
                             ancestry: get_ancestry(ci_type),
                             ancestry_depth: level_depth,
                             ref_id: f[:ref_id]
                           }
                         end
  )
end

unless account.cloned_account?
  # Seed level 0 CI types
  seed_ci_types(cmdb_ci_type_data, account, 0)

  # Seed level 1 to 4 CI types
  [1, 2, 3, 4].each do |level|
    level_data = safe_send("cmdb_ci_type_level#{level + 1}_data")
    parent_types = types_hash(level_data, account)
    seed_ci_types(level_data, account, level, parent_types)
  end
end
