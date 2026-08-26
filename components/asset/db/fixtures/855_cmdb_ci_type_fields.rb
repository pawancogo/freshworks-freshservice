account = Account.current

def self.cmdb_ci_type_field_data
  ci_fields = [
    { name: 'Product', label: 'Product', description: '', position: 1, table_name: 'cmdb_ci_level_0_fields', column_name: 'bigint_ci_01', parent_name: 'Hardware', required: true, col_type: 'bigint' },
    { name: 'Vendor', label: 'Vendor', description: '', position: 2, table_name: 'cmdb_ci_level_0_fields', column_name: 'bigint_ci_02', parent_name: 'Hardware', required: false, col_type: 'bigint' },
    { name: 'Cost', label: 'Cost', description: '', position: 3, table_name: 'cmdb_ci_level_0_fields', column_name: 'decimal_ci_01', parent_name: 'Hardware', required: false, col_type: 'number' },
    { name: 'Warranty', label: 'Warranty', description: '', position: 4, table_name: 'cmdb_ci_level_0_fields', column_name: 'integer_ci_02', parent_name: 'Hardware', required: false, col_type: 'integer' },
    { name: 'Acquisition Date', label: 'Acquisition Date', description: '', position: 5, table_name: 'cmdb_ci_level_0_fields', column_name: 'datetime_ci_01', parent_name: 'Hardware', required: false, col_type: 'date' },
    { name: 'Warranty Expiry Date', label: 'Warranty Expiry Date', description: '', position: 6, table_name: 'cmdb_ci_level_0_fields', column_name: 'datetime_ci_02', parent_name: 'Hardware', required: false, col_type: 'date' },
    { name: 'Domain', label: 'Domain', description: '', position: 7, table_name: 'cmdb_ci_level_0_fields', column_name: 'bigint_ci_03', parent_name: 'Hardware', required: false, col_type: 'bigint' },
    { name: 'Asset State', label: 'Asset State', description: '', position: 8, table_name: 'cmdb_ci_level_0_fields', column_name: 'integer_ci_01', parent_name: 'Hardware', required: true, col_type: 'integer' },
    { name: 'Serial Number', label: 'Serial Number', description: '', position: 10, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_02', parent_name: 'Hardware', required: false, col_type: 'text' },
    { name: 'Last Audit Date', label: 'Last Audit Date', description: '', position: 11, table_name: 'cmdb_ci_level_0_fields', column_name: 'datetime_ci_03', parent_name: 'Hardware', required: false, col_type: 'date' },

    { name: 'Bandwidth', label: 'Bandwidth', description: '', position: 1, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_01', parent_name: 'Network', required: false, col_type: 'text' },
    { name: 'Network Range', label: 'Network Range', description: '', position: 2, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_02', parent_name: 'Network', required: false, col_type: 'text' },

    { name: 'Product', label: 'Product', description: '', position: 1, table_name: 'cmdb_ci_level_0_fields', column_name: 'bigint_ci_01', parent_name: 'Consumable', required: true, col_type: 'bigint' },
    { name: 'Vendor', label: 'Vendor', description: '', position: 2, table_name: 'cmdb_ci_level_0_fields', column_name: 'bigint_ci_02', parent_name: 'Consumable', required: false, col_type: 'bigint' },
    { name: 'State', label: 'State', description: '', position: 3, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_01', parent_name: 'Consumable', required: false, choices: [['In Use'], ['Missing'], ['In Stock']], col_type: 'dropdown' },
    { name: 'Quantity', label: 'Quantity', description: '', position: 4, table_name: 'cmdb_ci_level_0_fields', column_name: 'integer_ci_01', parent_name: 'Consumable', required: false, col_type: 'integer' },

    { name: 'Status', label: 'Status', description: '', position: 1, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_01', parent_name: 'Document', required: false, choices: [['Draft'], ['Approved'], ['Unapproved']], col_type: 'dropdown' },
    { name: 'Type', label: 'Type', description: '', position: 2, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_03', parent_name: 'Document', required: false, choices: [['Policy'], ['Procedure'], ['Reference']], col_type: 'dropdown' },
    { name: 'Version', label: 'Version', description: '', position: 3, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_02', parent_name: 'Document', required: false, col_type: 'text' },

    { name: 'OS', label: 'OS', description: 'Operating System', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Computer', required: false, choices: [['Windows'], ['Linux'], ['Mac'], ['Solaris'], ['Aix']], col_type: 'dropdown' },
    { name: 'OS Version', label: 'OS Version', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Computer', required: false, col_type: 'text' },
    { name: 'OS Service Pack', label: 'OS Service Pack', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Computer', required: false, col_type: 'text' },
    { name: 'Memory', label: 'Memory(GB)', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'decimal_ci_01', parent_name: 'Computer', required: false, col_type: 'number' },
    { name: 'Disk Space', label: 'Disk Space(GB)', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'bigint_ci_01', parent_name: 'Computer', required: false, col_type: 'bigint' },
    { name: 'CPU Speed', label: 'CPU Speed(GHz)', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'decimal_ci_02', parent_name: 'Computer', required: false, col_type: 'number' },
    { name: 'CPU Core Count', label: 'CPU Core Count', description: '', position: 7, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_01', parent_name: 'Computer', required: false, col_type: 'integer' },
    { name: 'MAC Address', label: 'MAC Address', description: '', position: 8, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Computer', required: false, col_type: 'text' },
    # The below UUID field is not added initially, so the position and column_name values are not same for all account. It should not be hard coded any where else
    { name: 'UUID', label: 'UUID', description: '', position: 9, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Computer', required: false, col_type: 'text' },
    { name: 'Hostname', label: 'Hostname', description: '', position: 10, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Computer', required: false, col_type: 'text' },
    { name: 'Computer IP Address', label: 'IP Address', description: '', position: 11, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_49', parent_name: 'Computer', required: false, col_type: 'text' },
    { name: 'Last login by', label: 'Last login by', description: '', position: 12, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_48', parent_name: 'Computer', required: false, col_type: 'text' },

    { name: 'Firmware', label: 'Firmware', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Router', required: false, col_type: 'text' },
    { name: 'Firmware Version', label: 'Firmware Version', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Router', required: false, col_type: 'text' },
    { name: 'IP Address', label: 'IP Address', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Router', required: false, col_type: 'text' },
    { name: 'Ports', label: 'Ports', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_01', parent_name: 'Router', required: false, col_type: 'integer' },
    { name: 'MAC Address', label: 'MAC Address', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Router', required: false, col_type: 'text' },
    { name: 'Subnet Mask', label: 'Subnet Mask', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Router', required: false, col_type: 'text' },

    { name: 'Firmware', label: 'Firmware', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Switch', required: false, col_type: 'text' },
    { name: 'Firmware Version', label: 'Firmware Version', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Switch', required: false, col_type: 'text' },
    { name: 'IP Address', label: 'IP Address', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Switch', required: false, col_type: 'text' },
    { name: 'Ports', label: 'Ports', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_01', parent_name: 'Switch', required: false, col_type: 'integer' },
    { name: 'MAC Address', label: 'MAC Address', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Switch', required: false, col_type: 'text' },
    { name: 'Subnet Mask', label: 'Subnet Mask', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Switch', required: false, col_type: 'text' },

    { name: 'Firmware', label: 'Firmware', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Access Point', required: false, col_type: 'text' },
    { name: 'Firmware Version', label: 'Firmware Version', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Access Point', required: false, col_type: 'text' },
    { name: 'IP Address', label: 'IP Address', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Access Point', required: false, col_type: 'text' },
    { name: 'Ports', label: 'Ports', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_01', parent_name: 'Access Point', required: false, col_type: 'integer' },
    { name: 'MAC Address', label: 'MAC Address', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Access Point', required: false, col_type: 'text' },
    { name: 'Subnet Mask', label: 'Subnet Mask', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Access Point', required: false, col_type: 'text' },

    { name: 'Firmware', label: 'Firmware', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Firewall', required: false, col_type: 'text' },
    { name: 'Firmware Version', label: 'Firmware Version', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Firewall', required: false, col_type: 'text' },
    { name: 'IP Address', label: 'IP Address', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Firewall', required: false, col_type: 'text' },
    { name: 'Ports', label: 'Ports', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_01', parent_name: 'Firewall', required: false, col_type: 'integer' },
    { name: 'MAC Address', label: 'MAC Address', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Firewall', required: false, col_type: 'text' },
    { name: 'Subnet Mask', label: 'Subnet Mask', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Firewall', required: false, col_type: 'text' },

    { name: "SLA", label: "SLA(Availability in %)", description: "Availability", position: 1, table_name: "cmdb_ci_level_1_fields", column_name: "decimal_ci_01", parent_name: "IT Service", required: false, col_type: "number" },
    { name: 'Operational Status', label: 'Operational Status', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'IT Service', required: false, col_type: 'text' },
    { name: "Service Support Hours", label: "Service Support Hours", description: "", position: 3, table_name: "cmdb_ci_level_1_fields", column_name: "string_ci_02", parent_name: "IT Service", required: false, col_type: "text" },
    { name: "Cost", label: "Cost", description: "", position: 4, table_name: "cmdb_ci_level_1_fields", column_name: "decimal_ci_02", parent_name: "Business Service", required: false, col_type: "number" },

    { name: 'SLA', label: 'SLA(Availability in %)', description: 'Availability', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'decimal_ci_01', parent_name: 'Business Service', required: false, col_type: 'number' },
    { name: 'Cost', label: 'Cost', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'decimal_ci_02', parent_name: 'Business Service', required: false, col_type: 'number' },

    { name: 'Printer Type', label: 'Printer Type', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Printer', required: false, choices: [['InkJet'], ['Dot Matrix'], ['Laser'], ['Others']], col_type: 'dropdown' },
    { name: 'IP Address', label: 'IP Address', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Printer', required: false, col_type: 'text' },
    { name: 'MAC Address', label: 'MAC Address', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Printer', required: false, col_type: 'text' },
    { name: 'Subnet Mask', label: 'Subnet Mask', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Printer', required: false, col_type: 'text' },

    { name: 'Drive Type', label: 'Drive Type', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Disk', required: false, choices: [['CD ROM/RW'], ['DVD'], ['NFS'], ['Network Drive'], ['Logical Drive'], ['Others']], col_type: 'dropdown' },
    { name: 'Disk Space', label: 'Disk Space(GB)', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'bigint_ci_01', parent_name: 'Disk', required: false, col_type: 'bigint' },
    { name: 'Free Space', label: 'Free Space(GB)', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'bigint_ci_02', parent_name: 'Disk', required: false, col_type: 'bigint' },
    { name: 'Free Space Checked On', label: 'Free Space Checked On', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Disk', required: false, col_type: 'date' },

    { name: 'FootPrint', label: 'FootPrint', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Rack', required: false, col_type: 'text' },
    { name: 'Power Consumption', label: 'Power Consumption', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Rack', required: false, col_type: 'text' },
    { name: 'Rack Units', label: 'Rack Units', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Rack', required: false, col_type: 'integer' },
    { name: 'Rack Units In Use', label: 'Rack Units In Use', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'Rack', required: false, col_type: 'integer' },

    { name: 'IP Address', label: 'IP Address', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'UPS', required: false, col_type: 'text' },
    { name: 'Battery Status', label: 'Battery Status', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'UPS', required: false, choices: [['Low'], ['Normal'], ['Depleted']], col_type: 'dropdown' },
    { name: 'Battery Voltage', label: 'Battery Voltage', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'UPS', required: false, col_type: 'integer' },
    { name: 'Battery Current', label: 'Battery Current', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'UPS', required: false, col_type: 'integer' },

    { name: 'OS', label: 'OS', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Mobile', required: false, choices: [['iOS 7'], ['Android 4.4'], ['Blackberry'], ['Symbian'], ['Windows Phone']], col_type: 'dropdown' },
    { name: 'OS Version', label: 'OS Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Mobile', required: false, col_type: 'text' },
    { name: 'Memory', label: 'Memory', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Mobile', required: false, col_type: 'text' },
    { name: 'IMEI Number', label: 'IMEI Number', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Mobile', required: false, col_type: 'text' },

    { name: 'OS', label: 'OS', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Tablet', required: false, choices: [['iOS 7'], ['Android 4.4'], ['Blackberry'], ['Symbian'], ['Windows Phone']], col_type: 'dropdown' },
    { name: 'OS Version', label: 'OS Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Tablet', required: false, col_type: 'text' },
    { name: 'Memory', label: 'Memory', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Tablet', required: false, col_type: 'text' },
    # Cloud Fields Cloud
    { name: 'Cloud Cost', label: 'Cost', description: '', position: 1, table_name: 'cmdb_ci_level_0_fields', column_name: 'decimal_ci_01', parent_name: 'Cloud', required: false, col_type: 'number' },
    { name: 'Cloud Last Audit Date', label: 'Last Audit Date', description: '', position: 2, table_name: 'cmdb_ci_level_0_fields', column_name: 'datetime_ci_01', parent_name: 'Cloud', required: false, col_type: 'date' },
    { name: 'Region', label: 'Region', description: '', position: 3, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_01', parent_name: 'Cloud', required: false, choices: Cmdb::StaticDropDownField::REGIONS.map { |item| [item] }, col_type: 'dropdown' },
    { name: 'CD Availability Zone', label: 'Availability Zone', description: '', position: 4, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_02', parent_name: 'Cloud', required: false, choices: Cmdb::StaticDropDownField::AZ_LIST.map { |item| [item] }, col_type: 'dropdown' },
    { name: 'Provider Type', label: 'Provider', description: '', position: 5, table_name: 'cmdb_ci_level_0_fields', column_name: 'string_ci_03', parent_name: 'Cloud', required: false, field_options: { 'static_choices' => true }, col_type: 'dropdown' },
    { name: 'Logical Processors', label: 'Logical Processors', description: '', position: 1, table_name: 'cmdb_ci_level_3_fields', column_name: 'integer_ci_01', parent_name: 'VMware Server', required: false, col_type: 'integer' },
    { name: 'NIC Count', label: 'NIC Count', description: '', position: 2, table_name: 'cmdb_ci_level_3_fields', column_name: 'integer_ci_02', parent_name: 'VMware Server', required: false, col_type: 'integer' },

    { name: 'System OID', label: 'System OID', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'SNMP', required: false, col_type: 'text' },
    { name: 'Mac Address', label: 'Mac Address', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'SNMP', required: false, col_type: 'text' },

    # Volume Fields start here
    { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Volume', required: false, col_type: 'text' },
    { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Volume', required: false, col_type: 'text' },
    { name: 'Volume Type', label: 'Volume Type', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Volume', required: false, col_type: 'text' },
    { name: 'CD Volume Size', label: 'Size(GB)', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Default Volume', required: false, col_type: 'text' },
    { name: 'CD Volume State', label: 'State', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Default Volume', required: false, choices: [['In-use'], ['Available']], col_type: 'dropdown' },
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
    { name: 'Disk Tier', label: 'Disk Tier', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default Azure Disk', required: false, col_type: 'text' },

    # VMware VCenter Disk Fields start here
    { name: 'Datacenter', label: 'Datacenter', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text' },
    { name: 'Cluster', label: 'Cluster', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text' },
    { name: 'File Name', label: 'File Name', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text' },
    { name: 'CD Status', label: 'Status', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text' },
    { name: 'vDisk Id', label: 'vDiskId', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'text' },
    { name: 'Key', label: 'Key', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'integer' },
    { name: 'Unit Number', label: 'Unit Number', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'Default VMware VCenter Disk', required: false, col_type: 'integer' },
    # VMware VCenter Disk Fields end here

    # Services Fields
    { name: 'Health', label: 'Health', description: '', position: 1, table_name: 'cmdb_ci_level_0_fields', column_name: 'integer_ci_01', parent_name: 'Services', required: false, col_type: 'integer' }
  ]
  ci_fields_basic_cloud_discovery = [
    # VM Fields start here
    { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
    { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
    { name: 'CD Instance Type', label: 'Instance Type', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Virtual Machine', required: false, choices: Cmdb::StaticDropDownField::INSTANCE_TYPE_TOP_50.map { |item| [item] }, col_type: 'dropdown' },
    { name: 'Private Address', label: 'Private Address', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
    { name: 'Public Address', label: 'Public Address', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_04', parent_name: 'Default Virtual Machine', required: false, col_type: 'text' },
    { name: 'VM State', label: 'State', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_05', parent_name: 'Default Virtual Machine', required: false, choices: [['Pending'], ['Running'], ['Stopped'], ['Suspended'], ['Unknown']], col_type: 'dropdown' },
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
    { name: 'Instance Lifecycle', label: 'Instance Lifecycle', description: '', position: 16, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_11', parent_name: 'Default AWS VM', required: false, choices: [['spot'], ['scheduled'], ['normal']], col_type: 'dropdown' },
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
    # GCP VM Fields start here
    # { name: 'CPU Platform', label: 'CPU Platform', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'GCP VM', required: false, col_type: 'text' },
    # { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'GCP VM', required: false, col_type: 'text' },
    # { name: 'Deletion Protection', label: 'Deletion Protection', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'GCP VM', required: false, col_type: 'text' },
    # { name: 'Machine Type', label: 'Machine Type', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'GCP VM', required: false, col_type: 'text' },
    # { name: 'Network Interfaces Name', label: 'Network Interfaces Name', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'GCP VM', required: false, col_type: 'text' },
    # { name: 'Service Accounts Email', label: 'Service Accounts Email', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'GCP VM', required: false, col_type: 'text' },
    # GCP VM Fields ends here
    # Host Fields start here
    { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Host', required: false, col_type: 'text' },
    { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Host', required: false, col_type: 'text' },
    { name: 'Memory Size', label: 'Memory Size(GB)', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'decimal_ci_01', parent_name: 'Default Host', required: false, col_type: 'number' },
    { name: 'CPU Core Count', label: 'CPU Core Count', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_01', parent_name: 'Default Host', required: false, col_type: 'integer' },
    { name: 'Total Disk Size', label: 'Total Disk Size(GB)', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'integer_ci_02', parent_name: 'Default Host', required: false, col_type: 'integer' },
    { name: 'State', label: 'State', description: '', position: 6, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Host', required: false, choices: [['Powered Off'], ['Powered On'], ['Stand By'], ['Unknown']], col_type: 'dropdown' },
    { name: 'IP Address', label: 'IP Address', description: '', position: 7, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Host', required: false, col_type: 'text' },
    { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 8, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Host', required: false, col_type: 'date' },
    # Host Fields end here
    # VMware VCenter Host fields start here
    { name: 'DNS Name', label: 'DNS Name', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Datacenter', label: 'Datacenter', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Cluster', label: 'Cluster', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Resource Group', label: 'Resource Group', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Folder', label: 'Folder', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Datastore', label: 'Datastore', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Hypervisor', label: 'Hypervisor', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Connection State', label: 'Connection State', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default VMware VCenter Host', required: false, choices: [['Connected'], ['Disconnected'], ['Not Responding']], col_type: 'dropdown' },
    { name: 'CPU Speed', label: 'CPU Speed(GHz)', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'number' },
    { name: 'OS Type', label: 'OS Type', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Bios UUID', label: 'Bios UUID', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_10', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Moid', label: 'MoRef ID', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_11', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Instance UUID', label: 'Instance UUID', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_12', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'CD Serial Number', label: 'Serial Number', description: '', position: 14, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_13', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Product Line ID', label: 'Product Line ID', description: '', position: 15, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_14', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    { name: 'Hardware Vendor', label: 'Hardware Vendor', description: '', position: 16, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_15', parent_name: 'Default VMware VCenter Host', required: false, col_type: 'text' },
    # VMware VCenter Host fields end here

    # VMware VCenter VM Fields start here
    { name: 'Hostname', label: 'Hostname', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Datacenter', label: 'Datacenter', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Cluster', label: 'Cluster', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Resource group', label: 'Resource group', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Folder', label: 'Folder', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Datastore', label: 'Datastore', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Num of CPU', label: 'Number of CPU', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'integer' },
    { name: 'Memory Size', label: 'Memory Size(GB)', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'decimal_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'number' },
    { name: 'Bios UUID', label: 'Bios UUID', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Moid', label: 'Moref ID', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_08', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Instance UUID', label: 'Instance UUID', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_09', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'VCenter Instance UUID', label: 'VCenter Instance UUID', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_10', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Firmware', label: 'Firmware', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_11', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Guest Full Name', label: 'Guest Full Name', description: '', position: 14, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_12', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Version', label: 'Version', description: '', position: 15, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_13', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'text' },
    { name: 'Template', label: 'Template', description: '', position: 16, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default VMware VCenter VM', required: false, col_type: 'checkbox' },
    # VMware VCenter VM Fields end here
  ]
  ci_fields.concat(ci_fields_basic_cloud_discovery) unless Account.current.advanced_cloud_hierarchy_migration?

  unless Account.current.itam_dynamic_dropdown?
    field_names_to_find = ['Region', 'CD Availability Zone']
    field_names_to_find << 'CD Instance Type' unless Account.current.advanced_cloud_hierarchy_migration?
    field_index = ci_fields.each_with_index.filter_map { |field, index| index if field_names_to_find.include?(field[:name]) }
    field_index.each do |index|
      update_dropdown_choice(ci_fields[index])
    end
  end
  ci_fields
end

def self.update_dropdown_choice(item)
  item[:field_options] = { 'static_choices' => true }
  item.delete(:choices)
end

unless account.cloned_account?
  parent_types = types_hash(cmdb_ci_type_field_data, account)
  AssetTypeFieldsUtil.seed_ci_fields(cmdb_ci_type_field_data, parent_types, account)
end
