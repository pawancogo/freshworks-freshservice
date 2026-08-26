# frozen_string_literal: true

module Asset
  module CloudDiscoveryPhase3FieldsConstants
    extend self

    def cmdb_cd_p3_aws_field_data
      [
        # Key Pair Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Key Pair', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Key Pair', required: false, col_type: 'text' },
        # Key Pair Fields end here

        # AWS Key Pair Fields start here
        { name: 'Finger Print', label: 'Fingerprint', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Key Pair', required: false, col_type: 'text' },
        { name: 'Key Pair State', label: 'State', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Key Pair', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown' },
        # AWS Key Pair Fields end here

        # S3 Bucket Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Object Storage', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Object Storage', required: false, col_type: 'text' },
        # S3 Bucket Fields end here

        # AWS S3 Bucket Fields start here
        { name: 'Owner ID', label: 'Owner ID', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS S3 Bucket', required: false, col_type: 'text' },
        { name: 'Owner Name', label: 'Owner Name', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS S3 Bucket', required: false, col_type: 'text' },
        { name: 'Created Time', label: 'Created Time', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default AWS S3 Bucket', required: false, col_type: 'date'},
        # AWS S3 Bucket Fields end here
      ]
    end

    def cmdb_cd_p3_azure_field_data
      [
        # Key Vault Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Key Vault', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Key Vault', required: false, col_type: 'text' },
        # Key Vault Fields end here

        # Azure Key Vault Fields start here
        { name: 'Resource Type', label: 'Resource Type', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Key Vault', required: false, col_type: 'text' },
        # Azure Key Vault Fields end here

        # Subscription Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Subscription', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Subscription', required: false, col_type: 'text' },
        # Subscription Fields end here

        # Azure Subscription Fields start here
        { name: 'Authorization Source', label: 'Authorization Source', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Subscription', required: false, col_type: 'text' },
        { name: 'Tenant ID', label: 'Tenant ID', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure Subscription', required: false, col_type: 'text' },
        { name: 'Subscription State', label: 'Subscription State', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure Subscription', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown' },
        { name: 'Location Placement ID', label: 'Location Placement ID', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure Subscription', required: false, col_type: 'text' },
        { name: 'Quota ID', label: 'Quota ID', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure Subscription', required: false, col_type: 'text' },
        { name: 'Spending Limit', label: 'Spending Limit', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default Azure Subscription', required: false, col_type: 'text'},
        # Azure Subscription Fields end here

        # Resource Group Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Resource Group', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Resource Group', required: false, col_type: 'text' },
        # Resource Group Fields end here

        # Azure Resource Group Fields start here
        { name: 'Resource Type', label: 'Resource Type', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Resource Group', required: false, col_type: 'text' },
        { name: 'Provisioning State', label: 'Provisioning State', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure Resource Group', required: false, col_type: 'text'},
        # Azure Resource Group Fields end here

        # Azure Application Gateway start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Application Gateway', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Application Gateway', required: false, col_type: 'text' },
        # Azure Application Gateway Fields end here

        # Azure Application Gateway Fields start here
        { name: 'Resource Type', label: 'Resource Type', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default Azure Application Gateway', required: false, col_type: 'text' },
        { name: 'AG SKU Name', label: 'SKU Name', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default Azure Application Gateway', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown' },
        { name: 'AG SKU Tier', label: 'SKU Tier', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default Azure Application Gateway', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown' },
        { name: 'AG Provisioning State', label: 'Provisioning State', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default Azure Application Gateway', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown' },
        { name: 'Operational State', label: 'Operational State', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default Azure Application Gateway', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown' },
        { name: 'Resource GUID', label: 'Resource GUID', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default Azure Application Gateway', required: false, col_type: 'text' },
        { name: 'Enable Http', label: 'Enable Http2', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default Azure Application Gateway', required: false, col_type: 'checkbox' },
        { name: 'Minimum Capacity', label: 'Minimum Capacity', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default Azure Application Gateway', required: false, col_type: 'integer' },
        { name: 'Maximum Capacity', label: 'Maximum Capacity', description: '', position: 9, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_02', parent_name: 'Default Azure Application Gateway', required: false, col_type: 'integer' }
        # Azure Application Gateway Fields end here
      ]
    end

    def cmdb_cd_vmware_image_field_data
      [
        # VMware Vcenter Image fields start here
        {name: 'Hostname', label: 'Hostname', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Datacenter', label: 'Datacenter', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Cluster', label: 'Cluster', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Resource group', label: 'Resource group', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Folder', label: 'Folder', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Datastore', label: 'Datastore', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Num of CPU', label: 'Number of CPU', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'integer'},
        {name: 'Memory Size', label: 'Memory Size(GB)', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'number'},
        {name: 'Bios UUID', label: 'Bios UUID', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Moid', label: 'MoRef ID', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Instance UUID', label: 'Instance UUID', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'VCenter Instance UUID', label: 'VCenter Instance UUID', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_10', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Firmware', label: 'Firmware', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_11', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Guest Full Name', label: 'Guest Full Name', description: '', position: 14, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_12', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'},
        {name: 'Version', label: 'Version', description: '', position: 15, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_13', parent_name: 'Default VMware VCenter Image', required: false, col_type: 'text'}
        # VMware Vcenter Image fields end here
      ]
    end
    # rubocop:enable Metrics/MethodLength
  end
end
