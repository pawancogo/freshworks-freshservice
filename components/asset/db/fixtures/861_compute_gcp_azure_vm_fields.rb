# frozen_string_literal: true

account = Account.current

def self.cmdb_cloud_field_data
  Asset::CloudDiscoveryDataConstants.cmdb_compute_type_gcp_azure_vm_fields
end
unless account.cloned_account?
  ActiveRecord::Base.transaction do
    parent_types = types_hash(cmdb_cloud_field_data, account)
    AssetTypeFieldsUtil.seed_ci_fields(cmdb_cloud_field_data, parent_types, account)
  end
end
