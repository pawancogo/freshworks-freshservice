# frozen_string_literal: true

module Asset
  module CloudDiscoveryPhase2FieldsConstants
    extend self

    def cmdb_cd_v3_field_data
      v3_field_data = [
        # Datacenter Fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default CD Datacenter', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default CD Datacenter', required: false, col_type: 'text'},
        {name: 'State', label: 'State', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default CD Datacenter', required: false, choices: [['gray'], ['green'], ['red'], ['yellow']], col_type: 'dropdown'},
        # Datacenter Fields end here
        # VMware VCenter Datacenter fields start here
        {name: 'Datastores', label: 'Datastores', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'integer'},
        {name: 'Networks', label: 'Networks', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'integer'},
        {name: 'Clusters', label: 'Clusters', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_03', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'integer'},
        {name: 'Hosts', label: 'Host', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_04', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'integer'},
        {name: 'Virtual Machines', label: 'Virtual Machines', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_05', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'integer'},
        {name: 'Datastore Folder', label: 'Datastore Folder', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'text'},
        {name: 'Network Folder', label: 'Network Folder', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'text'},
        {name: 'Host Folder', label: 'Host Folder', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'text' },
        {name: 'Virtual Machine Folder', label: 'Virtual Machine Folder', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'text'},
        {name: 'Total CPU', label: 'Total CPU(GHz)', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'number'},
        {name: 'Total Memory', label: 'Total Memory(GB)', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_02', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'number'},
        {name: 'Total Storage', label: 'Total Storage(GB)', description: '', position: 16, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_03', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'number'},
        {name: 'Moid', label: 'MoRef ID', description: '', position: 19, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter Datacenter', required: false, col_type: 'text'},
        # VMware VCenter Datacenter fields end here
      ]
      v3_field_data.concat(cd_v3_datastore_network_resource_pool_field_data)
      v3_field_data
    end

    def cmdb_cd_v4_field_data
      [
        # Image fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Image', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Image', required: false, col_type: 'text'},
        {name: 'Image Source', label: 'Image Source', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Image', required: false, col_type: 'text'},
        {name: 'Guest OS', label: 'Guest OS', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Image', required: false, choices: [['Windows'], ['Linux']], col_type: 'dropdown'},
        # Image fields end here

        # AWS Image fields start here
        {name: 'Created Time', label: 'Created Time', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default AWS Image', required: false, col_type: 'date'},
        {name: 'Image Type', label: 'Image Type', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Image', required: false, choices: [['machine'], ['kernel'], ['ramdisk']], col_type: 'dropdown'},
        {name: 'State', label: 'State', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Image', required: false, choices: [['available'], ['pending'], ['failed']], col_type: 'dropdown'},
        {name: 'Hypervisor', label: 'Hypervisor', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Image', required: false, col_type: 'text'},
        {name: 'Root Device Name', label: 'Root Device Name', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS Image', required: false, col_type: 'text'},
        {name: 'Root Device Type', label: 'Root Device Type', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default AWS Image', required: false, choices: [['ebs'], ['instance-store']], col_type: 'dropdown'},
        {name: 'Virtualization Type', label: 'Virtualization Type', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default AWS Image', required: false, choices: [['hvm'], ['paravirtual']], col_type: 'dropdown'},
        {name: 'Public', label: 'Public', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default AWS Image', required: false, col_type: 'checkbox' }, # Indicates that the image is a private image
        # AWS Image fields end here

        # Azure Image fields start here
        {name: 'Resource Type', label: 'Resource Type', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Image', required: false, col_type: 'text'},
        {name: 'OS State', label: 'OS State', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure Image', required: false, choices: [['Generalized'], ['Specialized']], col_type: 'dropdown'},
        {name: 'Provisioning State', label: 'Provisioning State', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure Image', required: false, col_type: 'text'},
        {name: 'Resource group', label: 'Resource group', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure Image', required: false, col_type: 'text'},
        {name: 'Subscription ID', label: 'Subscription ID', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure Image', required: false, col_type: 'text'},
        # Azure Image fields end here

        # LB fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Load Balancer', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Load Balancer', required: false, col_type: 'text'},
        {name: 'DNS Name', label: 'DNS Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Load Balancer', required: false, col_type: 'text'},
        # LB fields end here

        # AWS LB fields start here
        {name: 'Canonical Hosted Zone ID', label: 'Canonical Hosted Zone ID', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS LB', required: false, col_type: 'text'},
        {name: 'Created Time', label: 'Created Time', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default AWS LB', required: false, col_type: 'date'},
        {name: 'Scheme', label: 'Scheme', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS LB', required: false, col_type: 'text'},
        {name: 'VPC ID', label: 'VPC ID', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS LB', required: false, col_type: 'text'},
        {name: 'Availability Zone', label: 'Availability Zone', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS LB', required: false, col_type: 'text' },
        {name: 'State', label: 'State', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default AWS LB', required: false, choices: [['active'], ['provisioning'], ['active_impaired'], ['failed']], col_type: 'dropdown'},
        {name: 'Resource Type', label: 'Resource Type', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default AWS LB', required: false, col_type: 'text'},
        {name: 'Load Balancer Addresses', label: 'Load Balancer Addresses', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default AWS LB', required: false, col_type: 'text'},
        # {name: 'Security Groups', label: 'Security Groups', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default AWS LB', required: false, col_type: 'text'},
        {name: 'IP Address Type', label: 'IP Address Type', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default AWS LB', required: false, col_type: 'text'},
        {name: 'FQDN', label: 'FQDN', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default AWS LB', required: false, col_type: 'text'},
        # AWS LB fields start here

        # Azure LB fields start here
        {name: 'Resource URI', label: 'Resource URI', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure LB', required: false, col_type: 'text'},
        {name: 'Resource Type', label: 'Resource Type', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure LB', required: false, col_type: 'text'},
        {name: 'CD Provisioning State', label: 'Provisioning State', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure LB', required: false, choices: [['Deleting'], ['Failed'], ['Succeeded'], ['Updating']], col_type: 'dropdown'},
        {name: 'CD SKU Name', label: 'SKU Name', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure LB', required: false, choices: [['Basic'], ['Gateway'], ['Standard']], col_type: 'dropdown'},
        {name: 'SKU Tier', label: 'SKU Tier', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure LB', required: false, choices: [['Regional'], ['Global']], col_type: 'dropdown'},
        {name: 'Resource Group', label: 'Resource Group', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default Azure LB', required: false, col_type: 'text'},
        {name: 'Subscription ID', label: 'Subscription ID', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default Azure LB', required: false, col_type: 'text'},
        # Azure LB fields end here

        # Security group fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Security Group', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Security Group', required: false, col_type: 'text'},
        {name: 'Inbound Rules Count', label: 'Inbound Rules Count', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Security Group', required: false, col_type: 'integer'},
        {name: 'Outbound Rules Count', label: 'Outbound Rules Count', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Security Group', required: false, col_type: 'integer'},
        # Security group fields end here

        # AWS Security group fields start here
        {name: 'Owner ID', label: 'Owner ID', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Security Group', required: false, col_type: 'text'},
        {name: 'Description', label: 'Description', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Security Group', required: false, col_type: 'text'},
        {name: 'VPC ID', label: 'VPC ID', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Security Group', required: false, col_type: 'text'},
        # AWS Security group fields end here

        # Azure Security group fields start here
        {name: 'Resource URI', label: 'Resource URI', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Security Group', required: false, col_type: 'text'},
        {name: 'Instance Type', label: 'Instance Type', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure Security Group', required: false, col_type: 'text'},
        {name: 'CD Provisioning State', label: 'Provisioning State', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure Security Group', required: false, choices: [['Deleting'], ['Failed'], ['Succeeded'], ['Updating']], col_type: 'dropdown'},
        {name: 'Resource Group', label: 'Resource Group', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure Security Group', required: false, col_type: 'text'},
        {name: 'Subscription ID', label: 'Subscription ID', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure Security Group', required: false, col_type: 'text'},
        # Azure Security group fields end here

        # NI fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Network Interface', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Network Interface', required: false, col_type: 'text'},
        {name: 'MAC Address', label: 'MAC Address', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Network Interface', required: false, col_type: 'text'},
        {name: 'Public DNS Name', label: 'Public DNS Name', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Network Interface', required: false, col_type: 'text'},
        {name: 'Private IP Address', label: 'Private IP Address', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Default Network Interface', required: false, col_type: 'text'},
        # {name: 'Subnet ID', label: 'Subnet ID', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Default Network Interface', required: false, col_type: 'text'},
        {name: 'State', label: 'State', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Default Network Interface', required: false, choices: [['Attached'], ['Unattached']], col_type: 'dropdown'},
        # NI fields end here

        # AWS NI fileds start here
        {name: 'Attachment Time', label: 'Attachment Time', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default AWS Network Interface', required: false, col_type: 'date'},
        {name: 'Attachment ID', label: 'Attachment ID', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        {name: 'Delete On Termination', label: 'Delete On Termination', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default AWS Network Interface', required: false, col_type: 'checkbox'},
        {name: 'Network Card Index', label: 'Network Card Index', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default AWS Network Interface', required: false, col_type: 'integer'},
        {name: 'Instance ID', label: 'Instance ID', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        {name: 'Attachment Status', label: 'Attachment Status', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Network Interface', required: false, choices: [['attaching'], ['attached'], ['detaching'], ['detached']], col_type: 'dropdown'},
        {name: 'IPv6 Addresses', label: 'IPv6 Addresses', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        {name: 'Owner ID', label: 'Owner ID', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        {name: 'Secondary Private IP Addresses', label: 'Secondary Private IP Addresses', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        {name: 'Private DNS Name', label: 'Private DNS Name', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        {name: 'Secondary Private DNS Names', label: 'Secondary Private DNS Names', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        # {name: 'Public IP', label: 'Public IP', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        {name: 'Requester ID', label: 'Requester ID', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        {name: 'Requester Managed', label: 'Requester Managed', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_02', parent_name: 'Default AWS Network Interface', required: false, col_type: 'checkbox'},
        {name: 'Source Destination Check', label: 'Source Destination Check', description: '', position: 14, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_03', parent_name: 'Default AWS Network Interface', required: false, col_type: 'checkbox'},
        {name: 'VPC ID', label: 'VPC ID', description: '', position: 15, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_10', parent_name: 'Default AWS Network Interface', required: false, col_type: 'text'},
        # AWS NI fileds end here

        # Azure NI fileds start here
        {name: 'Resource URI', label: 'Resource URI', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Network Interface', required: false, col_type: 'text'},
        {name: 'CD Provisioning State', label: 'Provisioning State', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure Network Interface', required: false, choices: [['Deleting'], ['Failed'], ['Succeeded'], ['Updating']], col_type: 'dropdown'},
        {name: 'Primary', label: 'Primary', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default Azure Network Interface', required: false, col_type: 'checkbox'},
        {name: 'NIC Type', label: 'NIC Type', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure Network Interface', required: false, choices: [['Elastic'], ['Standard']], col_type: 'dropdown'},
        {name: 'Resource Type', label: 'Resource Type', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure Network Interface', required: false, col_type: 'text'},
        {name: 'Resource Group', label: 'Resource Group', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure Network Interface', required: false, col_type: 'text'},
        {name: 'Subscription ID', label: 'Subscription ID', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default Azure Network Interface', required: false, col_type: 'text'},
        # Azure NI fileds end here

        # Public IP address fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Public IP Address', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Public IP Address', required: false, col_type: 'text'},
        {name: 'Public IP', label: 'Public IP Address', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Public IP Address', required: false, col_type: 'text'},
        {name: 'State', label: 'State', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Public IP Address', required: false, choices: [['Attached'], ['Unattached']], col_type: 'dropdown'},
        {name: 'Public DNS', label: 'Public DNS', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Default Public IP Address', required: false, col_type: 'text'},
        # Public IP address fields end here

        # AWS Public IP address fields start here
        {name: 'Instance ID', label: 'Instance ID', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Public IP Address', required: false, col_type: 'text'},
        {name: 'Allocation ID', label: 'Allocation ID', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Public IP Address', required: false, col_type: 'text'},
        {name: 'CD Domain', label: 'Domain', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Public IP Address', required: false, col_type: 'text'},
        {name: 'NIC ID', label: 'Network Interface ID', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS Public IP Address', required: false, col_type: 'text'},
        {name: 'Owner ID', label: 'Owner ID', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default AWS Public IP Address', required: false, col_type: 'text'},
        {name: 'Public IPv4 Pool', label: 'Public IPv4 Pool', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default AWS Public IP Address', required: false, col_type: 'text'},
        {name: 'Account ID', label: 'Account ID', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'bigint_ci_01', parent_name: 'Default AWS Public IP Address', required: false, col_type: 'bigint'},
        {name: 'Private IP', label: 'Private IP Address', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default AWS Public IP Address', required: false, col_type: 'text'},
        # AWS Public IP address fields end here

        # Azure Public IP address fields start here
        {name: 'Resource URI', label: 'Resource URI', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Public IP Address', required: false, col_type: 'text'},
        {name: 'CD Provisioning State', label: 'Provisioning State', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure Public IP Address', required: false, choices: [['Deleting'], ['Succeeded'], ['Failed'], ['Updating']], col_type: 'dropdown'},
        {name: 'IP Address Version', label: 'IP Address Version', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure Public IP Address', required: false, choices: [['IPv4'], ['IPv6']], col_type: 'dropdown'},
        {name: 'Allocation Method', label: 'Allocation Method', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure Public IP Address', required: false, choices: [['Dynamic'], ['Static']], col_type: 'dropdown'},
        {name: 'Idle Timeout Minutes', label: 'Idle Timeout(Minutes)', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default Azure Public IP Address', required: false, col_type: 'integer'},
        {name: 'Resource Type', label: 'Resource Type', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure Public IP Address', required: false, col_type: 'text'},
        {name: 'CD SKU Name', label: 'SKU Name', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default Azure Public IP Address', required: false, choices: [['Basic'], ['Standard']], col_type: 'dropdown'},
        {name: 'SKU Tier', label: 'SKU Tier', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default Azure Public IP Address', required: false, choices: [['Global'], ['Regional']], col_type: 'dropdown' },
        {name: 'Resource Group', label: 'Resource Group', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default Azure Public IP Address', required: false, col_type: 'text'},
        {name: 'Subscription ID', label: 'Subscription ID', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default Azure Public IP Address', required: false, col_type: 'text'},
        # Azure Public IP address fields start here

        # CD Database fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default CD Database', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default CD Database', required: false, col_type: 'text'},
        {name: 'CD Port', label: 'Port', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_01', parent_name: 'Default CD Database', required: false, col_type: 'integer'},
        {name: 'Engine Version', label: 'Engine Version', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default CD Database', required: false, col_type: 'text'},
        {name: 'Allocated Storage', label: 'Allocated Storage(GiB)', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_02', parent_name: 'Default CD Database', required: false, col_type: 'integer'},
        {name: 'Max Allocated Storage', label: 'Max Allocated Storage(GiB)', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_03', parent_name: 'Default CD Database', required: false, col_type: 'integer'},
        {name: 'Endpoint', label: 'Endpoint', description: '', position: 7, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default CD Database', required: false, col_type: 'text'},
        {name: 'Created Time', label: 'Created Time', description: '', position: 8, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default CD Database', required: false, col_type: 'date'},
        {name: 'Multiple Availability Zone', label: 'Multiple Availability Zone', description: '', position: 9, table_name: 'cmdb_ci_level_1_fields', column_name: 'boolean_ci_01', parent_name: 'Default CD Database', required: false, col_type: 'checkbox'},
        {name: 'License Model', label: 'License Model', description: '', position: 10, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Default CD Database', required: false, col_type: 'text'},
        {name: 'Database Class', label: 'Database Class', description: '', position: 11, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Default CD Database', required: false, field_options: {'static_choices' => true}, col_type: 'dropdown'},
        {name: 'Database Status', label: 'Status', description: '', position: 12, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_06', parent_name: 'Default CD Database', required: false, field_options: {'static_choices' => true}, col_type: 'dropdown'},
        # CD Database fields ends here

        # AWS RDS fields start here
        # {name: 'Security Group', label: 'Security Group', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS RDS', required: false, col_type: 'text'},
        # {name: 'Subnets', label: 'Subnets', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS RDS', required: false, col_type: 'text'},
        {name: 'Hosted Zone Id', label: 'Hosted Zone ID', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS RDS', required: false, col_type: 'text'},
        {name: 'Maintenance Window', label: 'Maintenance Window', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS RDS', required: false, col_type: 'text'},
        {name: 'Auto Minor Version Upgrade', label: 'Auto Minor Version Upgrade', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default AWS RDS', required: false, col_type: 'checkbox'},
        {name: 'Storage Type', label: 'Storage Type', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS RDS', required: false, col_type: 'text'},
        {name: 'CD Encrypted', label: 'Encrypted', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_02', parent_name: 'Default AWS RDS', required: false, col_type: 'checkbox'},
        {name: 'Kms Key Id', label: 'Kms Key ID', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS RDS', required: false, col_type: 'text'},
        {name: 'Deletion Protection', label: 'Deletion Protection', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_03', parent_name: 'Default AWS RDS', required: false, col_type: 'checkbox'},
        {name: 'Authentication Enabled', label: 'Authentication Enabled', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_04', parent_name: 'Default AWS RDS', required: false, col_type: 'checkbox'},
        {name: 'Account ID', label: 'Account ID', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'bigint_ci_01', parent_name: 'Default AWS RDS', required: false, col_type: 'bigint'},
        # AWS RDS fields ends here

        # VPC fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default VPC', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default VPC', required: false, col_type: 'text'},
        {name: 'CIDR Block', label: 'CIDR Block', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default VPC', required: false, col_type: 'text'},
        # VPC fields end here

        # AWS VPC fields start here
        {name: 'State', label: 'State', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS VPC', required: false, choices: [['available'], ['pending'], ['failed']], col_type: 'dropdown'},
        {name: 'Owner ID', label: 'Owner ID', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS VPC', required: false, col_type: 'text'},
        {name: 'Instance Tenancy', label: 'Instance Tenancy', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS VPC', required: false, col_type: 'text'},
        {name: 'Is Default', label: 'Is Default', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default AWS VPC', required: false, col_type: 'checkbox' },
        # AWS VPC fields end here

        # AZURE VPC fields start here
        {name: 'Resource URI', label: 'Resource URI', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure VPC', required: false, col_type: 'text'},
        {name: 'Resource Type', label: 'Resource Type', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure VPC', required: false, col_type: 'text'},
        {name: 'CD Provisioning State', label: 'Provisioning State', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure VPC', required: false, choices: [['Deleting'], ['Failed'], ['Succeeded'], ['Updating']], col_type: 'dropdown'},
        {name: 'DDOS Protection', label: 'DDOS Protection', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default Azure VPC', required: false, col_type: 'checkbox' },
        {name: 'Resource group', label: 'Resource group', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure VPC', required: false, col_type: 'text'},
        {name: 'Subscription ID', label: 'Subscription ID', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure VPC', required: false, col_type: 'text' },
        # AZURE VPC fields end here

        # Subnet fields start here
        {name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Subnet', required: false, col_type: 'text'},
        {name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Subnet', required: false, col_type: 'text'},
        {name: 'CIDR Block', label: 'CIDR Block', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Subnet', required: false, col_type: 'text'},
        # Subnet fields end here

        # AWS Subnet fields start here
        {name: 'Available IP Address Count', label: 'Available IP Address Count', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default AWS Subnet', required: false, col_type: 'integer'},
        {name: 'State', label: 'State', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Subnet', required: false, choices: [['available'], ['pending'], ['failed']], col_type: 'dropdown'},
        {name: 'VPC ID', label: 'VPC ID', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Subnet', required: false, col_type: 'text'},
        {name: 'Owner Id', label: 'Owner Id', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Subnet', required: false, col_type: 'text' },
        # AWS Subnet fields end here

        # AZURE Subnet fields start here
        {name: 'CD Provisioning State', label: 'Provisioning State', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Subnet', required: false, choices: [['Deleting'], ['Failed'], ['Succeeded'], ['Updating']], col_type: 'dropdown'},
        {name: 'Resource Type', label: 'Resource Type', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure Subnet', required: false, col_type: 'text'},
        {name: 'Resource group', label: 'Resource group', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure Subnet', required: false, col_type: 'text'},
        {name: 'Subscription ID', label: 'Subscription ID', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure Subnet', required: false, col_type: 'text' },
        {name: 'Network Name', label: 'Network Name', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure Subnet', required: false, col_type: 'text' }
        # AZURE Subnet fields end here
      ]
    end

    private

    def cd_v3_datastore_network_resource_pool_field_data
      [
        # Datastore Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Datastore', required: false, col_type: 'text'},
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Datastore', required: false, col_type: 'text'},
        { name: 'State', label: 'State', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Datastore', required: false, choices: [['gray'], ['green'], ['red'], ['yellow']], col_type: 'dropdown'},
        { name: 'Capacity', label: 'Size(GB)', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'decimal_ci_01', parent_name: 'Default Datastore', required: false, col_type: 'number'},
        { name: 'Free Space', label: 'Free Space(GB)', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'decimal_ci_02', parent_name: 'Default Datastore', required: false, col_type: 'number'},
        { name: 'Connection State', label: 'Connection State', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Datastore', required: false, choices: [['Connected'], ['Not Responding']], col_type: 'dropdown'},
        # Datacenter Fields end here
        # VMware VCenter Datastore Fields start here
        {name: 'Hosts', label: 'Host', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'integer'},
        {name: 'Virtual Machines', label: 'Virtual Machines', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'integer'},
        {name: 'Datastore Type', label: 'Type', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Datastore', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown'},
        {name: 'Url', label: 'Url', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'text'},
        {name: 'Max Virtual Disk Capacity', label: 'Max Virtual Disk Capacity(GB)', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'number'},
        {name: 'Multiple Host Access', label: 'Multiple Host Access', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'checkbox'},
        {name: 'Last Updated', label: 'Last Updated', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'date'},
        {name: 'Max Memory File Size', label: 'Max Memory File Size(GB)', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_02', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'number'},
        {name: 'Max File Size', label: 'Max File Size(GB)', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_03', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'number'},
        {name: 'Container ID', label: 'Container ID', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'text'},
        {name: 'Moid', label: 'MoRef ID', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter Datastore', required: false, col_type: 'text'},
        # VMware VCenter Datastore Fields end here
        # Network Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default CD Network', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default CD Network', required: false, col_type: 'text' },
        { name: 'State', label: 'State', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default CD Network', required: false, choices: [['gray'], ['green'], ['red'], ['yellow']], col_type: 'dropdown' },
        { name: 'Connection State', label: 'Connection State', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default CD Network', required: false, choices: [['Connected'], ['Not Responding']], col_type: 'dropdown' },
        # Network Fields end here
        # VMware VCenter Network fields start here
        { name: 'Hosts', label: 'Hosts', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default VMware VCenter Network', required: false, col_type: 'integer' },
        { name: 'Virtual Machines', label: 'Virtual Machines', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'Default VMware VCenter Network', required: false, col_type: 'integer' },
        { name: 'IP Pool Id', label: 'IP Pool Id', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Network', required: false, col_type: 'text' },
        { name: 'IP Pool Name', label: 'IP Pool Name', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Network', required: false, col_type: 'text' },
        { name: 'Moid', label: 'MoRef ID', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Network', required: false, col_type: 'text' },
        # VMware VCenter Network fields end here
        # Resource Pool Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Resource Pool', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Resource Pool', required: false, col_type: 'text' },
        { name: 'State', label: 'State', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Resource Pool', required: false, choices: [['gray'], ['green'], ['red'], ['yellow']], col_type: 'dropdown' },
        { name: 'Last Updated', label: 'Last Updated', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Resource Pool', required: false, col_type: 'date' },
        # Resource Pool Fields end here
        # VMware VCenter Resource Pool Fields start here
        { name: 'CPU Max Usage', label: 'CPU Max Usage(GHz)', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Resource Pool', required: false, col_type: 'text' },
        { name: 'CPU Reservation Used', label: 'CPU Reservation Used(GHz)', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Resource Pool', required: false, col_type: 'text' },
        { name: 'Memory Max Usage', label: 'Memory Max Usage(GB)', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Resource Pool', required: false, col_type: 'text' },
        { name: 'Memory Reservation Used', label: 'Memory Reservation Used(GB)', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter Resource Pool', required: false, col_type: 'text' },
        { name: 'Moid', label: 'MoRef ID', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter Resource Pool', required: false, col_type: 'text' }
        # VMware VCenter Resource Pool Fields end here
      ]
    end
  end
end
