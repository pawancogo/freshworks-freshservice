# frozen_string_literal: true

module Asset
  module CloudDiscoveryComputeFieldsConstants
    extend self

    def cmdb_hardware_and_computer_fields(max_position_hardware, max_position_computer, dynamic_conf_enabled = false)
      fields = [
        # Hardware fields to be seeded
        # D42 Type Subtype fields -5
        { name: 'Compute Type', label: 'Type', description: '', position: 1, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_51', parent_name: 'Hardware', required: false, field_options: {'static_choices' => true}, col_type: 'dropdown' },
        { name: 'Physical Subtype', label: 'Physical Subtype', description: '', position: 2, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_52', parent_name: 'Hardware', required: false, choices: Cmdb::StaticDropDownField::PHYSICAL_SUBTYPE.map { |item| [item] }, col_type: 'dropdown' },
        { name: 'Virtual Subtype', label: 'Virtual Subtype', description: '', position: 3, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_53', parent_name: 'Hardware', required: false, field_options: {'static_choices' => true}, col_type: 'dropdown' },
        { name: 'Region', label: 'Region', description: '', position: max_position_hardware + 1, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_54', parent_name: 'Hardware', required: false, choices: Cmdb::StaticDropDownField::REGIONS.map { |item| [item] }, col_type: 'dropdown' },
        { name: 'CD Availability Zone', label: 'Availability Zone', description: '', position: max_position_hardware + 2, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_55', parent_name: 'Hardware', required: false, choices: Cmdb::StaticDropDownField::AZ_LIST.map { |item| [item] }, col_type: 'dropdown' },
        # Computer fields to be seeded -7
        { name: 'Item ID', label: 'Item ID', description: '', position: max_position_computer + 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_51', parent_name: 'Computer', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: max_position_computer + 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_52', parent_name: 'Computer', required: false, col_type: 'text' },
        { name: 'Public Address', label: 'Public Address', description: '', position: max_position_computer + 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_53', parent_name: 'Computer', required: false, col_type: 'text' },
        {name:  'State', label: 'State', description: '', position: max_position_computer + 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_54', parent_name: 'Computer', required: false, choices: [['Pending'], ['Running'], ['Stopped'], ['Suspended'], ['Powered Off'], ['Powered On'], ['Stand By'], ['Unknown']], col_type: 'dropdown' },
        { name: 'CD Instance Type', label: 'Instance Type', description: '', position: max_position_computer + 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_55', parent_name: 'Computer', required: false, choices: Cmdb::StaticDropDownField::INSTANCE_TYPE_TOP_50.map { |item| [item] }, col_type: 'dropdown' },
        { name: 'Provider Type', label: 'Provider', description: '', position: max_position_computer + 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_56', parent_name: 'Computer', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp',  description: '', position: max_position_computer + 7, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_07', parent_name: 'Computer', required: false, col_type: 'date' }
      ]
      unless dynamic_conf_enabled
        update_dropdown_choice(fields[1]) # Physical subtype
        update_dropdown_choice(fields[3]) # Region
        update_dropdown_choice(fields[4]) # AZ
        update_dropdown_choice(fields[9]) # Instance type
      end
      fields.deep_freeze
    end

    def update_dropdown_choice(item)
      item[:field_options] = { 'static_choices' => true }
      item.delete(:choices)
    end

    def cmdb_compute_type_aws_vm_node_fields
      [
        # K8s Node to be seeded -2
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 1, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_01', parent_name: 'Default Compute Node', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 2, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_02', parent_name: 'Default Compute Node', required: false, col_type: 'text' },
        # AWS K8s Node to be seeded -4
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 1, table_name: 'cmdb_ci_level_4_fields', column_name: 'string_ci_01', parent_name: 'Default Compute AWS Node', required: false, col_type: 'text' },
        { name: 'Architecture', label: 'Architecture', description: '', position: 2, table_name: 'cmdb_ci_level_4_fields', column_name: 'string_ci_02', parent_name: 'Default Compute AWS Node', required: false, col_type: 'text' },
        { name: 'Operating System', label: 'Operating System', description: '', position: 3, table_name: 'cmdb_ci_level_4_fields', column_name: 'string_ci_03', parent_name: 'Default Compute AWS Node', required: false, col_type: 'text' },
        { name: 'OS Image', label: 'OS Image', description: '', position: 4, table_name: 'cmdb_ci_level_4_fields', column_name: 'string_ci_04', parent_name: 'Default Compute AWS Node', required: false, col_type: 'text' },
        # AWS EC2 Fields start here -17
        { name: 'Account ID', label: 'Account ID', description: '', position: 1, table_name: 'cmdb_ci_level_3_fields', column_name: 'bigint_ci_02', parent_name: 'Default Compute AWS VM', required: false, col_type: 'bigint' },
        { name: 'CD Instance ID', label: 'Instance ID', description: '', position: 2, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_13', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'AMI Launch Index', label: 'AMI Launch Index', description: '', position: 3, table_name: 'cmdb_ci_level_3_fields', column_name: 'integer_ci_02', parent_name: 'Default Compute AWS VM', required: false, col_type: 'integer' },
        { name: 'Image ID', label: 'Image ID', description: '', position: 4, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_01', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'Key Name', label: 'Key Name', description: '', position: 5, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_02', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'Launch Time', label: 'Launch Time', description: '', position: 6, table_name: 'cmdb_ci_level_3_fields', column_name: 'datetime_ci_01', parent_name: 'Default Compute AWS VM', required: false, col_type: 'date' },
        { name: 'Monitoring State', label: 'Monitoring State', description: '', position: 7, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_03', parent_name: 'Default Compute AWS VM', required: false, choices: [['disabled'], ['pending'], ['enabled'], ['disabling']], col_type: 'dropdown' },
        { name: 'Platform', label: 'Platform', description: '', position: 8, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_04', parent_name: 'Default Compute AWS VM', required: false, choices: [['windows']], col_type: 'dropdown' },
        { name: 'Private DNS Name', label: 'Private DNS Name', description: '', position: 9, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_05', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'Public DNS Name', label: 'Public DNS Name', description: '', position: 10, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_06', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'Subnet ID', label: 'Subnet ID', description: '', position: 11, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_07', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'VPC ID', label: 'VPC ID', description: '', position: 12, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_08', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'EBS Optimized', label: 'EBS Optimized', description: '', position: 13, table_name: 'cmdb_ci_level_3_fields', column_name: 'boolean_ci_01', parent_name: 'Default Compute AWS VM', required: false, col_type: 'checkbox' },
        { name: 'Hypervisor', label: 'Hypervisor', description: '', position: 14, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_09', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'IAM Instance Profile', label: 'IAM Instance Profile', description: '', position: 15, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_10', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        { name: 'Instance Lifecycle', label: 'Instance Lifecycle', description: '', position: 16, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_11', parent_name: 'Default Compute AWS VM', required: false, choices: [['spot'], ['scheduled'], ['normal']], col_type: 'dropdown' },
        { name: 'Security Groups', label: 'Security Groups', description: '', position: 17, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_12', parent_name: 'Default Compute AWS VM', required: false, col_type: 'text' },
        # AWS EC2 Fields end here
      ].deep_freeze
    end

    def cmdb_compute_type_gcp_azure_vm_fields
      [
        # Default Azure VM Fields start here -7
        { name: 'Resource URI', label: 'Resource URI', description: '', position: 1, table_name: 'cmdb_ci_level_3_fields', column_name: 'text_ci_01', parent_name: 'Default Compute Azure VM', required: false, col_type: 'text' },
        { name: 'Subscription ID', label: 'Subscription ID', description: '', position: 2, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_01', parent_name: 'Default Compute Azure VM', required: false, col_type: 'text' },
        { name: 'Publisher', label: 'Publisher', description: '', position: 3, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_02', parent_name: 'Default Compute Azure VM', required: false, col_type: 'text' },
        { name: 'Offer', label: 'Offer', description: '', position: 4, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_03', parent_name: 'Default Compute Azure VM', required: false, col_type: 'text' },
        { name: 'SKU', label: 'SKU', description: '', position: 5, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_04', parent_name: 'Default Compute Azure VM', required: false, col_type: 'text' },
        { name: 'OS Disk Name', label: 'OS Disk Name', description: '', position: 6, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_05', parent_name: 'Default Compute Azure VM', required: false, col_type: 'text' },
        { name: 'Computer Name', label: 'Computer Name', description: '', position: 7, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_06', parent_name: 'Default Compute Azure VM', required: false, col_type: 'text' },
        # Default Azure VM Fields ends here
        # GCP VM Fields start here --11
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 1, table_name: 'cmdb_ci_level_3_fields', column_name: 'datetime_ci_01', parent_name: 'Default Compute GCP VM', required: false, col_type: 'date' },
        { name: 'On Host Maintenance', label: 'On Host Maintenance', description: '', position: 2, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_01', parent_name: 'Default Compute GCP VM', required: false, choices: [['MIGRATE'], ['TERMINATE']], col_type: 'dropdown' }, # ['MIGRATE'], ['TERMINATE']
        { name: 'Automatic Restart', label: 'Automatic Restart', description: '', position: 3, table_name: 'cmdb_ci_level_3_fields', column_name: 'boolean_ci_01', parent_name: 'Default Compute GCP VM', required: false, col_type: 'checkbox' },
        { name: 'Preemptible', label: 'Preemptible', description: '', position: 4, table_name: 'cmdb_ci_level_3_fields', column_name: 'boolean_ci_02', parent_name: 'Default Compute GCP VM', required: false, col_type: 'checkbox' },
        { name: 'Start Restricted', label: 'Start Restricted', description: '', position: 5, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_02', parent_name: 'Default Compute GCP VM', required: false, col_type: 'text' },
        { name: 'Enable Display', label: 'Enable Display', description: '', position: 6, table_name: 'cmdb_ci_level_3_fields', column_name: 'boolean_ci_03', parent_name: 'Default Compute GCP VM', required: false, col_type: 'checkbox' },
        { name: 'Enable Secure Boot', label: 'Enable Secure Boot', description: '', position: 7, table_name: 'cmdb_ci_level_3_fields', column_name: 'boolean_ci_04', parent_name: 'Default Compute GCP VM', required: false, col_type: 'checkbox' },
        { name: 'Last Start Timestamp', label: 'Last Start Timestamp', description: '', position: 8, table_name: 'cmdb_ci_level_3_fields', column_name: 'datetime_ci_02', parent_name: 'Default Compute GCP VM', required: false, col_type: 'date' },
        { name: 'Last Stop Timestamp', label: 'Last Stop Timestamp', description: '', position: 9, table_name: 'cmdb_ci_level_3_fields', column_name: 'datetime_ci_03', parent_name: 'Default Compute GCP VM', required: false, col_type: 'date' },
        { name: 'Self Link', label: 'Self Link', description: '', position: 10, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_03', parent_name: 'Default Compute GCP VM', required: false, col_type: 'text' },
        { name: 'Deletion Protection', label: 'Deletion Protection', description: '', position: 11, table_name: 'cmdb_ci_level_3_fields', column_name: 'boolean_ci_05', parent_name: 'Default Compute GCP VM', required: false, col_type: 'checkbox' }
        # GCP VM Fields end here
      ].deep_freeze
    end

    def cmdb_compute_type_vmware_vm_host_fields
      [
        # VMware VCenter Host fields start here --14
        {name: 'DNS Name', label: 'DNS Name', description: '', position: 1, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_01', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Datacenter', label: 'Datacenter', description: '', position: 2, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_02', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Cluster', label: 'Cluster', description: '', position: 3, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_03', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Resource Group', label: 'Resource Group', description: '', position: 4, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_04', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Folder', label: 'Folder', description: '', position: 5, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_05', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Datastore', label: 'Datastore', description: '', position: 6, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_06', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Hypervisor', label: 'Hypervisor', description: '', position: 7, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_07', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Connection State', label: 'Connection State', description: '', position: 8, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_08', parent_name: 'Default Compute VMware VCenter Host', required: false, choices: [['Connected'], ['Disconnected'], ['Not Responding']], col_type: 'dropdown'},
        # {name: 'CPU Speed', label: 'CPU Speed(GHz)', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'number'},
        {name: 'OS Type', label: 'OS Type', description: '', position: 9, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_09', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Bios UUID', label: 'Bios UUID', description: '', position: 10, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_10', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Moid', label: 'MoRef ID', description: '', position: 11, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_11', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Instance UUID', label: 'Instance UUID', description: '', position: 12, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_12', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        # {name: 'CD Serial Number', label: 'Serial Number', description: '', position: 14, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_13', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Product Line ID', label: 'Product Line ID', description: '', position: 13, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_13', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        {name: 'Hardware Vendor', label: 'Hardware Vendor', description: '', position: 14, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_14', parent_name: 'Default Compute VMware VCenter Host', required: false, col_type: 'text'},
        # VMware VCenter Host fields end here

        # VMware VCenter VM Fields start here -13
        # {name: 'Hostname', label: 'Hostname', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Datacenter', label: 'Datacenter', description: '', position: 1, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_01', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Cluster', label: 'Cluster', description: '', position: 2, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_02', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Resource group', label: 'Resource group', description: '', position: 3, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_03', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Folder', label: 'Folder', description: '', position: 4, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_04', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Datastore', label: 'Datastore', description: '', position: 5, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_05', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Num of CPU', label: 'Number of CPU', description: '', position: 6, table_name: 'cmdb_ci_level_3_fields', column_name: 'integer_ci_01', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'integer'},
        # {name: 'Memory Size', label: 'Memory Size(GB)', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'number'},
        {name: 'Bios UUID', label: 'Bios UUID', description: '', position: 7, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_06', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Moid', label: 'Moref ID', description: '', position: 8, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_07', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Instance UUID', label: 'Instance UUID', description: '', position: 9, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_08', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'VCenter Instance UUID', label: 'VCenter Instance UUID', description: '', position: 10, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_09', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Firmware', label: 'Firmware', description: '', position: 11, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_10', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Guest Full Name', label: 'Guest Full Name', description: '', position: 12, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_11', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Version', label: 'Version', description: '', position: 13, table_name: 'cmdb_ci_level_3_fields', column_name: 'string_ci_12', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'text'},
        {name: 'Template', label: 'Template', description: '', position: 14, table_name: 'cmdb_ci_level_3_fields', column_name: 'boolean_ci_01', parent_name: 'Default Compute VMware VCenter VM', required: false, col_type: 'checkbox'},
        # VMware VCenter VM Fields end here
      ].deep_freeze
    end
    # rubocop:enable Metrics/MethodLength
  end
end
