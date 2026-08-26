# frozen_string_literal: true

module Asset
  module CloudDiscoveryEksFieldsConstants
    extend self

    def cmdb_eks_kubernetes_field_data
      eks_field_data = eks_deployment_field_data
      eks_field_data.concat(eks_namespace_pod_field_data)
      eks_field_data.concat(eks_replica_set_services_field_data)
      eks_field_data.concat(eks_config_map_job_field_data)
      eks_field_data.concat(eks_cron_job_daemon_set_field_data)
      eks_field_data.concat(eks_stateful_set_field_data)
      Account.current.advanced_cloud_hierarchy_migration? ? eks_field_data : eks_field_data.concat(eks_field_data_basic_cloud_discovery)
    end

    private

    def eks_field_data_basic_cloud_discovery
      [
        # Node Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Node', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Node', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Node', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Node', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Node', required: false, col_type: 'date' },
        # Node Fields end here

        # Kubernetes Node Fields start here
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Node', required: false, col_type: 'text' },
        { name: 'Architecture', label: 'Architecture', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Node', required: false, col_type: 'text' },
        { name: 'Operating System', label: 'Operating System', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Node', required: false, col_type: 'text' },
        { name: 'OS Image', label: 'OS Image', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS Node', required: false, col_type: 'text' },
        # Kubernetes Node Fields end here
      ]
    end

    def eks_stateful_set_field_data
      [
        # Stateful Set Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Stateful Set', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Stateful Set', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Stateful Set', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Stateful Set', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Stateful Set', required: false, col_type: 'date' },
        # Stateful Set Fields end here
        # Kubernetes Stateful Set Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Stateful Set', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Stateful Set', required: false, col_type: 'text' }
        # Kubernetes Stateful Set Fields end here
      ]
    end

    def eks_cron_job_daemon_set_field_data
      [
        # Cron Job Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Cron Job', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Cron Job', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Cron Job', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Cron Job', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Cron Job', required: false, col_type: 'date' },
        # Cron Job Fields end here
        # Kubernetes Cron Job Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Cron Job', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Cron Job', required: false, col_type: 'text' },
        # Kubernetes Cron Job Fields end here
        # Daemon Set Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Daemon Set', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Daemon Set', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Daemon Set', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Daemon Set', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Daemon Set', required: false, col_type: 'date' },
        # Daemon Set Fields end here
        # Kubernetes Daemon Set Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Daemon Set', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Daemon Set', required: false, col_type: 'text' },
        { name: 'Generation', label: 'Generation', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default AWS Daemon Set', required: false, col_type: 'integer' },
        # Kubernetes Daemon Set Fields end here
      ]
    end

    def eks_config_map_job_field_data
      [
        # Config Map Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Config Map', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Config Map', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Config Map', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Config Map', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Config Map', required: false, col_type: 'date' },
        # Config Map Fields end here
        # Kubernetes Config Map Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Config Map', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Config Map', required: false, col_type: 'text' },
        # Kubernetes Config Map Fields end here
        # Job Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Job', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Job', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Job', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Job', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Job', required: false, col_type: 'date' },
        # Job Fields end here
        # Kubernetes Job Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Job', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Job', required: false, col_type: 'text' },
        { name: 'Generation', label: 'Generation', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default AWS Job', required: false, col_type: 'integer' },
        # Kubernetes Job Fields end here
      ]
    end

    def eks_replica_set_services_field_data
      [
        # Replica Set Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Replica Set', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Replica Set', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Replica Set', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Replica Set', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Replica Set', required: false, col_type: 'date' },
        # Replica Set Fields end here
        # Kubernetes Replica Set Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Replica Set', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Replica Set', required: false, col_type: 'text' },
        { name: 'Replicas', label: 'Replicas', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Replica Set', required: false, col_type: 'text' },
        { name: 'Available Replicas', label: 'Available Replicas', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS Replica Set', required: false, col_type: 'text' },
        { name: 'Fully Labeled Replicas', label: 'Fully Labeled Replicas', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default AWS Replica Set', required: false, col_type: 'text' },
        { name: 'Ready Replicas', label: 'Ready Replicas', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default AWS Replica Set', required: false, col_type: 'text' },
        # Kubernetes Replica Set Fields end here
        # Service Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default CD Service', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default CD Service', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default CD Service', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default CD Service', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default CD Service', required: false, col_type: 'date' },
        # Service Fields end here
        # Kubernetes Service Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Service', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Service', required: false, col_type: 'text' },
        { name: 'Service Type', label: 'Type', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Service', required: false, col_type: 'text' },
        { name: 'Cluster IP', label: 'Cluster IP', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS Service', required: false, col_type: 'text' },
        # Kubernetes Service Fields end here
      ]
    end

    def eks_namespace_pod_field_data
      [
        # Namespace Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Namespace', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Namespace', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Namespace', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Namespace', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Namespace', required: false, col_type: 'date' },
        # Namespace Fields end here
        # Kubernetes Namespace Fields start here
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Namespace', required: false, col_type: 'text' },
        # Kubernetes Namespace Fields end here
        # Pod Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Pod', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Pod', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Pod', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Pod', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Pod', required: false, col_type: 'date' },
        # Pod Fields end here
        # Kubernetes Pod Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Pod', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Pod', required: false, col_type: 'text' },
        { name: 'Generate Name', label: 'Generate Name', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Pod', required: false, col_type: 'text' },
        { name: 'Phase', label: 'Phase', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS Pod', required: false, col_type: 'text' },
        # Kubernetes Pod Fields end here
      ]
    end

    def eks_deployment_field_data
      [
        # Deployment Fields start here
        { name: 'Item ID', label: 'Item ID', description: '', position: 1, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_50', parent_name: 'Default Deployment', required: false, col_type: 'text' },
        { name: 'Item Name', label: 'Item Name', description: '', position: 2, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_01', parent_name: 'Default Deployment', required: false, col_type: 'text' },
        { name: 'Cluster Name', label: 'Cluster Name', description: '', position: 3, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_02', parent_name: 'Default Deployment', required: false, col_type: 'text' },
        { name: 'Cluster Url', label: 'Cluster Url', description: '', position: 4, table_name: 'cmdb_ci_level_1_fields', column_name: 'string_ci_03', parent_name: 'Default Deployment', required: false, col_type: 'text' },
        { name: 'Creation Timestamp', label: 'Creation Timestamp', description: '', position: 5, table_name: 'cmdb_ci_level_1_fields', column_name: 'datetime_ci_01', parent_name: 'Default Deployment', required: false, col_type: 'date' },
        # Deployment Fields end here
        # Kubernetes Deployment Fields start here
        { name: 'Namespace', label: 'Namespace', description: '', position: 1, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_01', parent_name: 'Default AWS Deployment', required: false, col_type: 'text' },
        { name: 'Resource Version', label: 'Resource Version', description: '', position: 2, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_02', parent_name: 'Default AWS Deployment', required: false, col_type: 'text' },
        { name: 'Generation', label: 'Generation', description: '', position: 3, table_name: 'cmdb_ci_level_2_fields', column_name: 'integer_ci_01', parent_name: 'Default AWS Deployment', required: false, col_type: 'integer' },
        { name: 'Replicas', label: 'Replicas', description: '', position: 4, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_03', parent_name: 'Default AWS Deployment', required: false, col_type: 'text' },
        { name: 'Available Replicas', label: 'Available Replicas', description: '', position: 5, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_04', parent_name: 'Default AWS Deployment', required: false, col_type: 'text' },
        { name: 'Updated Replicas', label: 'Updated Replicas', description: '', position: 6, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_05', parent_name: 'Default AWS Deployment', required: false, col_type: 'text' },
        { name: 'Ready Replicas', label: 'Ready Replicas', description: '', position: 7, table_name: 'cmdb_ci_level_2_fields', column_name: 'string_ci_06', parent_name: 'Default AWS Deployment', required: false, col_type: 'text' },
        # Kubernetes Deployment Fields end here
      ]
    end
  end
end
