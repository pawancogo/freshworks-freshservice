# frozen_string_literal: true

module Asset
  module CloudDiscoveryLevel2AssetTypesConstants
    include Cmdb::CmdbConstants
    include Cmdb::StaticDropDownField
    extend self

    def cmdb_cd_p3_aws_level2_data
      [
        { name: 'Default Key Pair', label: 'Key Pair', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:key_pair]},
        { name: 'Default Object Storage', label: 'Object Storage', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:object_storage]}
      ]
    end

    def cmdb_cd_p3_azure_level2_data
      [
        { name: 'Default Key Vault', label: 'Key Vault', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:key_vault]},
        { name: 'Default Subscription', label: 'Subscription', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:subscription]},
        { name: 'Default Resource Group', label: 'Resource Group', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:resource_group]},
        { name: 'Default Application Gateway', label: 'Application Gateway', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:application_gateway]}
      ]
    end

    def cmdb_cd_v3_level2_data
      [
        {name: 'Default CD Datacenter', label: 'Datacenter', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:cd_datacenter]},
        {name: 'Default Datastore', label: 'Datastore', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:datastore]},
        {name: 'Default CD Network', label: 'Network', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:cd_network]},
        {name: 'Default Resource Pool', label: 'Resource Pool', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:resourcepool]}
      ]
    end

    def cmdb_cd_v4_level2_data
      [
        { name: 'Default Image', label: 'Image', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:image]},
        { name: 'Default Load Balancer', label: 'Load Balancer', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:load_balancer]},
        { name: 'Default Security Group', label: 'Security Group', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:security_group]},
        { name: 'Default Network Interface', label: 'Network Interface', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:network_interface]},
        { name: 'Default Public IP Address', label: 'Public IP Address', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:public_ip_address]},
        { name: 'Default CD Database', label: 'Database', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:cd_database]},
        { name: 'Default VPC', label: 'VPC', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:vpc]},
        { name: 'Default Subnet', label: 'Subnet', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:subnet]}
      ]
    end

    def cmdb_kubernetes_level2_data
      eks_level2_data = [
        { name: 'Default Deployment', label: 'K8s Deployment', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:deployment]},
        { name: 'Default Namespace', label: 'K8s Namespace', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:namespace]},
        { name: 'Default Pod', label: 'K8s Pod', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:pod]},
        { name: 'Default Replica Set', label: 'K8s Replica Set', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:replica_set]},
        { name: 'Default CD Service', label: 'K8s Service', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:cd_service]},
        { name: 'Default Config Map', label: 'K8s Config Map', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:config_map]},
        { name: 'Default Job', label: 'K8s Job', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:job]},
        { name: 'Default Cron Job', label: 'K8s Cron Job', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:cron_job]},
        { name: 'Default Daemon Set', label: 'K8s Daemon Set', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:daemon_set]},
        { name: 'Default Stateful Set', label: 'K8s Stateful Set', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:stateful_set]}
      ]
      basic_cloud_discovery_eks_level2 = [
        { name: 'Default Node', label: 'K8s Node-deprecated', description: '', parent_name: 'Cloud', ref_id: CI_TYPES[:node]}
      ]
      Account.current.advanced_cloud_hierarchy_migration? ? eks_level2_data : eks_level2_data.concat(basic_cloud_discovery_eks_level2)
    end
    # rubocop:enable Metrics/MethodLength
  end
end
