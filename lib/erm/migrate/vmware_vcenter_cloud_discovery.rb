# frozen_string_literal: true
module Erm::Migrate
  class VmwareVcenterCloudDiscovery
    include Asset::CloudDiscoveryDataConstants
    include CloudDiscoverySeedMethods
    def self.execute!(args = {})
      curr_account = Account.current
      begin
        Rails.logger.info("CMDB feature is not available for: #{curr_account.id}") && return unless curr_account.features_included?(:cmdb)
        return true if curr_account.is_sandbox?
        has_sandbox = curr_account.has_sandbox?
        seed_l2_data(curr_account, has_sandbox)
        seed_l3_data(curr_account, has_sandbox)
        if has_sandbox
          CloudDiscoverySeedMethods.clear_sandbox_cache(curr_account)
        end
        seed_cloud_field_data(curr_account, has_sandbox)
        seed_relation_types(curr_account, has_sandbox)
        true
      rescue => _exception
        Rails.logger.info("Failed to execute migration for VMware VCenter cloud discovery for account #{curr_account.id}")
        # rubocop:disable Rails/Output
        puts("Failed to execute migration for VMware VCenter cloud discovery for account #{curr_account.id}")
        # rubocop:enable Rails/Output
        false
      end
    end

    private

    def self.seed_l2_data(curr_account, has_sandbox)
      l2_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_v2_level2_data
      l2_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l2_data, curr_account)
      CloudDiscoverySeedMethods.create_ci_type(l2_data, l2_parent_hash, 2, has_sandbox, curr_account)
    end

    def self.seed_l3_data(curr_account, has_sandbox)
      l3_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_v2_level3_data
      l3_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l3_data, curr_account)
      CloudDiscoverySeedMethods.create_ci_type(l3_data, l3_parent_hash, 3, has_sandbox, curr_account)
    end

    def self.seed_cloud_field_data(curr_account, has_sandbox)
      cloud_field_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_v2_field_data
      parent_types = CloudDiscoverySeedMethods.parent_types_hash(cloud_field_data, curr_account)
      CloudDiscoverySeedMethods.create_field_info(cloud_field_data, parent_types, has_sandbox, curr_account)
    end

    def self.seed_relation_types(curr_account, has_sandbox)
      cd_relations_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_v2_relation_types
      CloudDiscoverySeedMethods.create_ci_relation_types(cd_relations_data, has_sandbox, curr_account)
    end
  end
end
