# frozen_string_literal: true

module Asset
  module CloudDiscoveryGcpFieldsConstants
    extend self

    def cmdb_gcp_field_data
      gcp_field_data = gcp_disk_image_field_data
      gcp_field_data.concat(gcp_sg_vpc_field_data)
      gcp_field_data.concat(gcp_subnet_pia_ni_field_data)
      gcp_field_data.concat(gcp_lb_bq_field_data)
      Account.current.advanced_cloud_hierarchy_migration? ? gcp_field_data : gcp_field_data.concat(gcp_field_data_basic_cloud_discovery)
    end

    private

    def gcp_disk_image_field_data
      [
        # GCP Disk fields start here
        { name: 'Self Link', label: 'Self Link', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP Disk', required: false, col_type: 'text' },
        { name: 'Source Image', label: 'Source Image', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP Disk', required: false, col_type: 'text' },
        { name: 'Last Attach Timestamp', label: 'Last Attach Timestamp', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP Disk', required: false, col_type: 'date' },
        { name: 'Physical Block Size Bytes', label: 'Physical Block Size (Bytes)', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'bigint_ci_01', parent_name: 'Default GCP Disk', required: false, col_type: 'bigint' },
        { name: 'Kind', label: 'Kind', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP Disk', required: false, col_type: 'text' },
        # GCP Disk fields end here
        # GCP Image fields start here
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP Image', required: false, col_type: 'date' },
        { name: 'Status', label: 'Status', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP Image', required: false, choices: [['FAILED'], ['PENDING'], ['READY']], col_type: 'dropdown' }, # ['FAILED'], ['PENDING'], ['READY']
        { name: 'Self Link', label: 'Self Link', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP Image', required: false, col_type: 'text' },
        { name: 'Source ID', label: 'Source ID', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP Image', required: false, col_type: 'text' },
        { name: 'Kind', label: 'Kind', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default GCP Image', required: false, col_type: 'text' },
        { name: 'Disk Size', label: 'Disk Size (GB)', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default GCP Image', required: false, col_type: 'integer' },
        { name: 'Storage Location', label: 'Storage Location', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default GCP Image', required: false, col_type: 'text' },
        # GCP Image fields end here
      ]
    end

    def gcp_lb_bq_field_data
      [
        # GCP load balancer fields start here #
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP LB', required: false, col_type: 'date' },
        { name: 'Balancing Mode', label: 'Balancing Mode', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP LB', required: false, col_type: 'text' },
        { name: 'Max Utilization', label: 'Max Utilization', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP LB', required: false, col_type: 'text' },
        { name: 'Capacity Scaler', label: 'Capacity Scaler', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP LB', required: false, col_type: 'text' },
        { name: 'Timeout', label: 'Timeout', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default GCP LB', required: false, col_type: 'integer' },
        { name: 'CD Port', label: 'Port', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_02', parent_name: 'Default GCP LB', required: false, col_type: 'integer' },
        { name: 'Protocol', label: 'Protocol', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default GCP LB', required: false, choices: [['HTTP'], ['HTTPS'], ['HTTP2'], ['TCP'], ['SSL'], ['UDP'], ['GRPC'], ['UNSPECIFIED']], col_type: 'dropdown' },
        { name: 'Port Name', label: 'Port Name', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default GCP LB', required: false, col_type: 'text' },
        { name: 'Enable CDN', label: 'Enable CDN', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default GCP LB', required: false, col_type: 'checkbox' },
        { name: 'Load Balancing Scheme', label: 'Load Balancing Scheme', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default GCP LB', required: false, choices: [['EXTERNAL_MANAGED'], ['EXTERNAL'], ['INTERNAL_MANAGED'], ['INTERNAL_SELF_MANAGED'], ['INTERNAL']], col_type: 'dropdown' },
        { name: 'Connection Draining Timeout', label: 'Connection Draining Timeout', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_03', parent_name: 'Default GCP LB', required: false, col_type: 'integer' },
        { name: 'Log Config Enable', label: 'Log Config Enable', description: '', position: 12, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_02', parent_name: 'Default GCP LB', required: false, col_type: 'checkbox' },
        { name: 'Locality LB Policy', label: 'Locality LB Policy', description: '', position: 13, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default GCP LB', required: false, choices: [['ROUND_ROBIN'], ['LEAST_REQUEST'], ['RING_HASH'], ['RANDOM'], ['ORIGINAL_DESTINATION'], ['MAGLEV']], col_type: 'dropdown' },
        # GCP load balancer fields ends here #

        # GCP bigquery table fields start here #
        { name: 'Friendly Name', label: 'Friendly Name', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP BigQuery Table', required: false, col_type: 'text' },
        { name: 'Type', label: 'Type', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP BigQuery Table', required: false, choices: [['TABLE'], ['VIEW'], ['EXTERNAL'], ['MATERIALIZED_VIEW'], ['SNAPSHOT']], col_type: 'dropdown' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP BigQuery Table', required: false, col_type: 'date' },
        { name: 'Expiration Timestamp', label: 'Expiration Timestamp', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_02', parent_name: 'Default GCP BigQuery Table', required: false, col_type: 'date' }
        # GCP bigquery table fields ends here #
      ]
    end

    def gcp_subnet_pia_ni_field_data
      [
        # GCP Subnet fields start here #
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP Subnet', required: false, col_type: 'date' },
        { name: 'Gateway Address', label: 'Gateway Address', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP Subnet', required: false, col_type: 'text' },
        { name: 'Self Link', label: 'Self Link', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP Subnet', required: false, col_type: 'text' },
        { name: 'Purpose', label: 'Purpose', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP Subnet', required: false, choices: [['PRIVATE'], ['REGIONAL_MANAGED_PROXY'], ['PRIVATE_SERVICE_CONNECT'], ['INTERNAL_HTTPS_LOAD_BALANCER']], col_type: 'dropdown' }, # ['PRIVATE'],['REGIONAL_MANAGED_PROXY'], ['PRIVATE_SERVICE_CONNECT'], ['INTERNAL_HTTPS_LOAD_BALANCER']
        { name: 'Stack Type', label: 'Stack Type', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default GCP Subnet', required: false, choices: [['IPV4_ONLY'], ['IPV4_IPV6']], col_type: 'dropdown' },
        { name: 'Network', label: 'Network', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default GCP Subnet', required: false, col_type: 'text' },
        { name: 'IP CIDR Range', label: 'IP CIDR Range', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default GCP Subnet', required: false, col_type: 'text' },
        { name: 'Private IP Google Access', label: 'Private IP Google Access', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default GCP Subnet', required: false, col_type: 'checkbox' }, # Whether the VMs in this subnet can access Google services without assigned external IP addresses
        { name: 'Private IPv6 Google Access', label: 'Private IPv6 Google Access', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default GCP Subnet', required: false, col_type: 'text' },
        # GCP Subnet fields ends here #

        # GCP public ip address fields start here #
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP Public IP Address', required: false, col_type: 'date' },
        { name: 'Self Link', label: 'Self Link', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP Public IP Address', required: false, col_type: 'text' },
        { name: 'Network Tier', label: 'Network Tier', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP Public IP Address', required: false, choices: [['PREMIUM'], ['STANDARD']], col_type: 'dropdown' },
        { name: 'Address Type', label: 'Address Type', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP Public IP Address', required: false, choices: [['INTERNAL'], ['EXTERNAL']], col_type: 'dropdown' },
        { name: 'Description', label: 'Description', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default GCP Public IP Address', required: false, col_type: 'text' },
        # GCP public ip address fields ends here #

        # GCP network interface fields start here #
        { name: 'Stack Type', label: 'Stack Type', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP Network Interface', required: false, choices: [['IPV4_ONLY'], ['IPV4_IPV6']], col_type: 'dropdown' },
        { name: 'Public IP Addresses', label: 'Public IP Addresses', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP Network Interface', required: false, col_type: 'text' },
        { name: 'Type', label: 'Type', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP Network Interface', required: false, choices: [['ONE_TO_ONE_NAT'], ['DIRECT_IPV6']], col_type: 'dropdown' },
        { name: 'NAT IP', label: 'NAT IP', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default GCP Network Interface', required: false, col_type: 'text' },
        { name: 'Network IP', label: 'Network IP', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default GCP Network Interface', required: false, col_type: 'text' },
        # GCP network interface fields ends here #
      ]
    end

    def gcp_sg_vpc_field_data
      [
        # GCP Security group fields start here #
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP Security Group', required: false, col_type: 'date' },
        { name: 'Priority', label: 'Priority', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default GCP Security Group', required: false, col_type: 'integer' },
        { name: 'Direction', label: 'Direction', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP Security Group', required: false, col_type: 'text' },
        { name: 'Disabled', label: 'Disabled', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default GCP Security Group', required: false, col_type: 'checkbox' },
        { name: 'Self Link', label: 'Self Link', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP Security Group', required: false, col_type: 'text' },
        { name: 'Description', label: 'Description', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP Security Group', required: false, col_type: 'text' },
        { name: 'Source Ranges', label: 'Source Ranges', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default GCP Security Group', required: false, col_type: 'text' },
        { name: 'Destination Ranges', label: 'Destination Ranges', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default GCP Security Group', required: false, col_type: 'text' },
        { name: 'Allowed IP Protocols', label: 'Allowed IP Protocols', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default GCP Security Group', required: false, col_type: 'text' },
        { name: 'Denied IP Protocols', label: 'Denied IP Protocols', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_07', parent_name: 'Default GCP Security Group', required: false, col_type: 'text' },
        { name: 'Log Config Enabled', label: 'Log Config Enabled', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_02', parent_name: 'Default GCP Security Group', required: false, col_type: 'text' },
        # GCP Security group fields ends here #

        # GCP VPC fields start here #
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP VPC', required: false, col_type: 'date' },
        { name: 'Self Link', label: 'Self Link', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP VPC', required: false, col_type: 'text' },
        { name: 'Auto Create Subnetworks', label: 'Auto Create Subnetworks', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default GCP VPC', required: false, col_type: 'checkbox' },
        { name: 'Routing Mode', label: 'Routing Mode', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP VPC', required: false, choices: [['REGIONAL'], ['GLOBAL']], col_type: 'dropdown' },
        { name: 'Network Firewall Policy Enforcement Order', label: 'Network Firewall Policy Enforcement Order', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP VPC', required: false, choices: [['AFTER_CLASSIC_FIREWALL'], ['BEFORE_CLASSIC_FIREWALL']], col_type: 'dropdown' }, # ['AFTER_CLASSIC_FIREWALL'], ['BEFORE_CLASSIC_FIREWALL']
        { name: 'Description', label: 'Description', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default GCP VPC', required: false, col_type: 'text' },
        # GCP VPC fields ends here #
      ]
    end

    def gcp_field_data_basic_cloud_discovery
      [
        # GCP VM Fields start here
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_01', parent_name: 'Default GCP VM', required: false, col_type: 'date' },
        { name: 'On Host Maintenance', label: 'On Host Maintenance', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default GCP VM', required: false, choices: [['MIGRATE'], ['TERMINATE']], col_type: 'dropdown' }, # ['MIGRATE'], ['TERMINATE']
        { name: 'Automatic Restart', label: 'Automatic Restart', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_01', parent_name: 'Default GCP VM', required: false, col_type: 'checkbox' },
        { name: 'Preemptible', label: 'Preemptible', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_02', parent_name: 'Default GCP VM', required: false, col_type: 'checkbox' },
        { name: 'Start Restricted', label: 'Start Restricted', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default GCP VM', required: false, col_type: 'text' },
        { name: 'Enable Display', label: 'Enable Display', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_03', parent_name: 'Default GCP VM', required: false, col_type: 'checkbox' },
        { name: 'Enable Secure Boot', label: 'Enable Secure Boot', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_04', parent_name: 'Default GCP VM', required: false, col_type: 'checkbox' },
        { name: 'Last Start Timestamp', label: 'Last Start Timestamp', description: '', position: 8, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_02', parent_name: 'Default GCP VM', required: false, col_type: 'date' },
        { name: 'Last Stop Timestamp', label: 'Last Stop Timestamp', description: '', position: 9, table_name: 'cmdb_ci_level_2_fields', column_name: 'datetime_ci_03', parent_name: 'Default GCP VM', required: false, col_type: 'date' },
        { name: 'Self Link', label: 'Self Link', description: '', position: 10, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default GCP VM', required: false, col_type: 'text' },
        { name: 'Deletion Protection', label: 'Deletion Protection', description: '', position: 11, table_name: 'cmdb_ci_level_2_fields', column_name: 'boolean_ci_05', parent_name: 'Default GCP VM', required: false, col_type: 'checkbox' },
        # GCP VM Fields end here
      ]
    end
  end
end
