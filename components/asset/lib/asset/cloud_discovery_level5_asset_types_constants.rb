# frozen_string_literal: true

module Asset
  module CloudDiscoveryLevel5AssetTypesConstants
    include Cmdb::CmdbConstants
    include Cmdb::StaticDropDownField
    extend self

    def cmdb_compute_type_data_level5
      [
        # Ci type of EVERY CITYPE to be changed AS PER PARENT.
        { name: 'Default Compute AWS Node', label: 'AWS K8s Node', description: '', parent_name: 'Default Compute Node', ref_id: CI_TYPES[:compute_aws_node] },
      ].deep_freeze
    end
    # rubocop:enable Metrics/MethodLength
  end
end
