# frozen_string_literal: true

module Asset
  module CloudDiscoveryLevel3AssetTypesConstants
    include Cmdb::CmdbConstants
    include Cmdb::StaticDropDownField
    extend self

    def cmdb_cd_v3_level3_data
      [
        {name: 'Default VMware VCenter Datacenter', label: 'VMware VCenter Datacenter', description: '', parent_name: 'Default CD Datacenter', ref_id: CI_TYPES[:vmware_vcenter_datacenter]},
        {name: 'Default VMware VCenter Datastore', label: 'VMware VCenter Datastore', description: '', parent_name: 'Default Datastore', ref_id: CI_TYPES[:vmware_vcenter_datastore]},
        {name: 'Default VMware VCenter Network', label: 'VMware VCenter Network', description: '', parent_name: 'Default CD Network', ref_id: CI_TYPES[:vmware_vcenter_network]},
        {name: 'Default VMware VCenter Resource Pool', label: 'VMware VCenter Resource Pool', description: '', parent_name: 'Default Resource Pool', ref_id: CI_TYPES[:vmware_vcenter_resourcepool]}
      ]
    end

    def cmdb_cd_p3_aws_level3_data
      [
        { name: 'Default AWS Key Pair', label: 'AWS Key Pair', description: '', parent_name: 'Default Key Pair', ref_id: CI_TYPES[:aws_key_pair] },
        { name: 'Default AWS S3 Bucket', label: 'AWS S3 Bucket', description: '', parent_name: 'Default Object Storage', ref_id: CI_TYPES[:aws_s3_bucket]}
      ]
    end

    def cmdb_cd_p3_azure_level3_data
      [
        { name: 'Default Azure Key Vault', label: 'Azure Key Vault', description: '', parent_name: 'Default Key Vault', ref_id: CI_TYPES[:azure_key_vault] },
        { name: 'Default Azure Subscription', label: 'Azure Subscription', description: '', parent_name: 'Default Subscription', ref_id: CI_TYPES[:azure_subscription]},
        { name: 'Default Azure Resource Group', label: 'Azure Resource Group', description: '', parent_name: 'Default Resource Group', ref_id: CI_TYPES[:azure_resource_group] },
        { name: 'Default Azure Application Gateway', label: 'Azure Application Gateway', description: '', parent_name: 'Default Application Gateway', ref_id: CI_TYPES[:azure_application_gateway]}
      ]
    end

    def cmdb_cd_v4_level3_data
      [
        { name: 'Default AWS Image', label: 'AWS Image', description: '', parent_name: 'Default Image', ref_id: CI_TYPES[:aws_image]},
        { name: 'Default Azure Image', label: 'Azure Image', description: '', parent_name: 'Default Image', ref_id: CI_TYPES[:azure_image]},
        { name: 'Default AWS LB', label: 'AWS LB', description: '', parent_name: 'Default Load Balancer', ref_id: CI_TYPES[:aws_lb]},
        { name: 'Default Azure LB', label: 'Azure LB', description: '', parent_name: 'Default Load Balancer', ref_id: CI_TYPES[:azure_lb]},
        { name: 'Default AWS Security Group', label: 'AWS Security Group', description: '', parent_name: 'Default Security Group', ref_id: CI_TYPES[:aws_security_group]},
        { name: 'Default Azure Security Group', label: 'Azure Security Group', description: '', parent_name: 'Default Security Group', ref_id: CI_TYPES[:azure_security_group]},
        { name: 'Default AWS Network Interface', label: 'AWS Network Interface', description: '', parent_name: 'Default Network Interface', ref_id: CI_TYPES[:aws_network_interface]},
        { name: 'Default Azure Network Interface', label: 'Azure Network Interface', description: '', parent_name: 'Default Network Interface', ref_id: CI_TYPES[:azure_network_interface]},
        { name: 'Default AWS Public IP Address', label: 'AWS Public IP Address', description: '', parent_name: 'Default Public IP Address', ref_id: CI_TYPES[:aws_public_ip_address]},
        { name: 'Default Azure Public IP Address', label: 'Azure Public IP Address', description: '', parent_name: 'Default Public IP Address', ref_id: CI_TYPES[:azure_public_ip_address]},
        { name: 'Default AWS RDS', label: 'AWS RDS', description: '', parent_name: 'Default CD Database', ref_id: CI_TYPES[:aws_rds]},
        { name: 'Default AWS VPC', label: 'AWS VPC', description: '', parent_name: 'Default VPC', ref_id: CI_TYPES[:aws_vpc]},
        { name: 'Default Azure VPC', label: 'Azure VPC', description: '', parent_name: 'Default VPC', ref_id: CI_TYPES[:azure_vpc]},
        { name: 'Default AWS Subnet', label: 'AWS Subnet', description: '', parent_name: 'Default Subnet', ref_id: CI_TYPES[:aws_subnet]},
        { name: 'Default Azure Subnet', label: 'Azure Subnet', description: '', parent_name: 'Default Subnet', ref_id: CI_TYPES[:azure_subnet]}
      ]
    end

    def cmdb_cd_vmware_image_level3_data
      [
        { name: 'Default VMware VCenter Image', label: 'VMware VCenter Image', description: '', parent_name: 'Default Image', ref_id: CI_TYPES[:vmware_vcenter_image]}
      ]
    end

    def cmdb_gcp_level3_data
      gcp_level3_data = [
        { name: 'Default GCP Disk', label: 'GCP Disk', description: '', parent_name: 'Default Volume', ref_id: CI_TYPES[:gcp_disk] },
        { name: 'Default GCP Image', label: 'GCP Image', description: '', parent_name: 'Default Image', ref_id: CI_TYPES[:gcp_image] },
        { name: 'Default GCP Security Group', label: 'GCP Security Group', description: '', parent_name: 'Default Security Group', ref_id: CI_TYPES[:gcp_security_group] },
        { name: 'Default GCP VPC', label: 'GCP VPC', description: '', parent_name: 'Default VPC', ref_id: CI_TYPES[:gcp_vpc] },
        { name: 'Default GCP Subnet', label: 'GCP Subnet', description: '', parent_name: 'Default Subnet', ref_id: CI_TYPES[:gcp_subnet] },
        { name: 'Default GCP Public IP Address', label: 'GCP Public IP Address', description: '', parent_name: 'Default Public IP Address', ref_id: CI_TYPES[:gcp_public_ip_address] },
        { name: 'Default GCP Network Interface', label: 'GCP Network Interface', description: '', parent_name: 'Default Network Interface', ref_id: CI_TYPES[:gcp_network_interface] },
        { name: 'Default GCP LB', label: 'GCP LB', description: '', parent_name: 'Default Load Balancer', ref_id: CI_TYPES[:gcp_lb] },
        { name: 'Default GCP BigQuery Table', label: 'GCP BigQuery Table', description: '', parent_name: 'Default CD Database', ref_id: CI_TYPES[:gcp_bigquery_table] }
      ]
      basic_cloud_discovery_gcp_level3_data = [
        { name: 'Default GCP VM', label: 'GCP VM-deprecated', description: '', parent_name: 'Default Virtual Machine', ref_id: CI_TYPES[:gcp_vm] }
      ]
      Account.current.advanced_cloud_hierarchy_migration? ? gcp_level3_data : gcp_level3_data.concat(basic_cloud_discovery_gcp_level3_data)
    end

    def cmdb_eks_kubernetes_level3_data
      eks_level3_data = [
        { name: 'Default AWS Deployment', label: 'AWS K8s Deployment', description: '', parent_name: 'Default Deployment', ref_id: CI_TYPES[:aws_deployment] },
        { name: 'Default AWS Namespace', label: 'AWS K8s Namespace', description: '', parent_name: 'Default Namespace', ref_id: CI_TYPES[:aws_namespace] },
        { name: 'Default AWS Pod', label: 'AWS K8s Pod', description: '', parent_name: 'Default Pod', ref_id: CI_TYPES[:aws_pod] },
        { name: 'Default AWS Replica Set', label: 'AWS K8s Replica Set', description: '', parent_name: 'Default Replica Set', ref_id: CI_TYPES[:aws_replica_set] },
        { name: 'Default AWS Service', label: 'AWS K8s Service', description: '', parent_name: 'Default CD Service', ref_id: CI_TYPES[:aws_service] },
        { name: 'Default AWS Config Map', label: 'AWS K8s Config Map', description: '', parent_name: 'Default Config Map', ref_id: CI_TYPES[:aws_config_map] },
        { name: 'Default AWS Job', label: 'AWS K8s Job', description: '', parent_name: 'Default Job', ref_id: CI_TYPES[:aws_job] },
        { name: 'Default AWS Cron Job', label: 'AWS K8s Cron Job', description: '', parent_name: 'Default Cron Job', ref_id: CI_TYPES[:aws_cron_job] },
        { name: 'Default AWS Daemon Set', label: 'AWS K8s Daemon Set', description: '', parent_name: 'Default Daemon Set', ref_id: CI_TYPES[:aws_daemon_set] },
        { name: 'Default AWS Stateful Set', label: 'AWS K8s Stateful Set', description: '', parent_name: 'Default Stateful Set', ref_id: CI_TYPES[:aws_stateful_set] }
      ]
      basic_cloud_discovery_eks_level3 = [
        { name: 'Default AWS Node', label: 'AWS K8s Node-deprecated', description: '', parent_name: 'Default Node', ref_id: CI_TYPES[:aws_node] }
      ]
      Account.current.advanced_cloud_hierarchy_migration? ? eks_level3_data : eks_level3_data.concat(basic_cloud_discovery_eks_level3)
    end

    def cmdb_compute_type_data_level3
      [
        { name: 'Default Compute Host', label: 'Host', description: '', parent_name: 'Computer', ref_id: CI_TYPES[:compute_host]},
      ].deep_freeze
    end
    # rubocop:enable Metrics/MethodLength
  end
end
