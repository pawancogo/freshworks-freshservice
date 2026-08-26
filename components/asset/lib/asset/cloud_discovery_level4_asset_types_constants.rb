# frozen_string_literal: true

module Asset
  module CloudDiscoveryLevel4AssetTypesConstants
    include Cmdb::CmdbConstants
    include Cmdb::StaticDropDownField
    extend self

    def cmdb_compute_type_data_level4
      [
        # CI type definitions
        { name: 'Default Compute AWS VM', label: 'AWS VM', description: '', parent_name: 'Server', ref_id: CI_TYPES[:compute_aws_vm]},
        { name: 'Default Compute Azure VM', label: 'Azure VM', description: '', parent_name: 'Server', ref_id: CI_TYPES[:compute_azure_vm]},
        { name: 'Default Compute GCP VM', label: 'GCP VM', description: '', parent_name: 'Server', ref_id: CI_TYPES[:compute_gcp_vm]},
        { name: 'Default Compute VMware VCenter VM', label: 'VMware VCenter VM', description: '', parent_name: 'Server', ref_id: CI_TYPES[:compute_vmware_vcenter_vm]},
        { name: 'Default Compute Node', label: 'K8s Node', description: '', parent_name: 'Server', ref_id: CI_TYPES[:compute_node]},
        { name: 'Default Compute VMware VCenter Host', label: 'VMware VCenter Host', description: '', parent_name: 'Default Compute Host', ref_id: CI_TYPES[:compute_vmware_vcenter_host]}
      ].deep_freeze
    end
    # rubocop:enable Metrics/MethodLength
  end
end
