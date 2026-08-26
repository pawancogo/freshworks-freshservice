# frozen_string_literal: true
module Asset
  module CloudAssetTypeFieldsHelper
    def cloud_discovery_fields
      ci_fields = [Asset::CloudDiscoveryDataConstants.cmdb_cd_v1_field_data, Asset::CloudDiscoveryDataConstants.cmdb_cd_v2_field_data, Asset::CloudDiscoveryDataConstants.cmdb_cd_v4_field_data, Asset::CloudDiscoveryDataConstants.cmdb_cd_v3_field_data, Asset::CloudDiscoveryDataConstants.cmdb_cd_vmware_image_field_data, Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_aws_field_data, Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_azure_field_data].flatten
      ci_fields = ci_fields.concat(Asset::CloudDiscoveryDataConstants.cmdb_gcp_field_data)
      ci_fields
    end

    def fetch_cloud_discovery_fields(ci_type)
      ancestry_types = []
      type_names = []
      type_ids = []
      cd_field_labels = []
      ancestry_types = Cmdb::CiType.find_from_cache(ids: ci_type.ancestry.split('/').map(&:to_i)) if ci_type.ancestry?
      (ancestry_types + [ci_type]).each do |type|
        type_names << type.name.split('_')[0..-2].join(' ')
        type_ids << type.id
      end
      cloud_discovery_fields.each { |field| cd_field_labels << field[:label] if type_names.include?(field[:parent_name].downcase) }
      Cmdb::CiTypeField.where({ label: cd_field_labels, ci_type_id: type_ids })
    end
  end
end
