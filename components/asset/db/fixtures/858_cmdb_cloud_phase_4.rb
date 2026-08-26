# frozen_string_literal: true
account = Account.current

def self.cmdb_cloud_field_data # 169 fields
  ci_fields = []
  ci_fields = ci_fields.concat(Asset::CloudDiscoveryDataConstants.cmdb_gcp_field_data)
  ci_fields = ci_fields.concat(Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_field_data)
  ci_fields
end
unless account.cloned_account?
  parent_types = types_hash(cmdb_cloud_field_data, account)
  AssetTypeFieldsUtil.seed_ci_fields(cmdb_cloud_field_data, parent_types, account)
end
