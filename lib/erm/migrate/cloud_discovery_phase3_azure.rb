
# frozen_string_literal: true
module Erm::Migrate
  class CloudDiscoveryPhase3Azure
    include Asset::CloudDiscoveryDataConstants
    include CloudDiscoverySeedMethods
    def self.execute!(args = {})
      curr_account = Account.current
      ActiveRecord::Base.transaction do
        begin
          return false unless feature_check(curr_account)
          handle_cloud_ci_type(curr_account, curr_account.has_sandbox?)
          Rails.logger.info("Cloud Discover Phase3 Azure | Overlapping cloud discovery phase3 azure ref_id(s) | for account ID #{curr_account.id}") && (return false) if cloud_discovery_phase3_azure_ref_id_duplicate_check(curr_account)
          Rails.logger.info("Cloud Discover Phase3 Azure | is sandbox account #{curr_account.is_sandbox?} | for account ID #{curr_account.id}") && (return false) if curr_account.is_sandbox?
          seed_l2_data(curr_account, curr_account.has_sandbox?)
          seed_l3_data(curr_account, curr_account.has_sandbox?)
          CloudDiscoverySeedMethods.clear_sandbox_cache(curr_account) if curr_account.has_sandbox?
          seed_cloud_field_data(curr_account, curr_account.has_sandbox?)
          true
        rescue => e
          Rails.logger.error("Cloud Discover Phase3 Azure | Failed start_migration | Rolling back for account ID #{curr_account.id} Exception message: #{e.message} Backtrace: #{e.backtrace[0, 12].join("\n\t")}")
          (raise ActiveRecord::Rollback)
        end
      end
    end

    private

    def self.feature_check(curr_account)
      Rails.logger.info("Cloud Discover Phase3 Azure | CMDB feature is not available | for account ID #{curr_account.id}") && (return false) unless curr_account.features_included?(:cmdb)
      Rails.logger.info("Cloud Discover Phase3 Azure | Cloud CI type does not exist | for account ID #{curr_account.id}") && (return false) unless check_cloud_type(curr_account)
      Rails.logger.info("Cloud Discover Phase3 Azure | Contains and Contained By relationship absent | for account ID #{curr_account.id}") && (return false) unless prev_feature_check(curr_account)
      true
    end

    def self.check_cloud_type(curr_account)
      main_cloud_status = cloud_exists?(curr_account, false)
      Rails.logger.info("Cloud Discover Phase3 Azure | check_cloud_type | for account ID #{curr_account.id}. main_cloud_status is #{main_cloud_status}")
      if curr_account.has_sandbox?
        sb_cloud_status = cloud_exists?(curr_account, true)
        main_cloud_status = (main_cloud_status.eql?(true) && sb_cloud_status.eql?(true)) ? true : false
        Rails.logger.info("Cloud Discover Phase3 Azure | check_cloud_type | for account ID #{curr_account.id}. main_cloud_status is #{main_cloud_status}. #{curr_account.sandbox_account_id}:#{sb_cloud_status}")
      end
      main_cloud_status
    end

    def self.cloud_exists?(current_account, is_sandbox)
      cloud_ci_type = nil
      if is_sandbox
        Sharding.select_sandbox_shard do
          Account.fetch_by_id(current_account.sandbox_account_id).make_current
          cloud_ci_type = Account.current.ci_types.where('ref_id = ?', 110000000000000).first
        end
      else
        cloud_ci_type = Account.current.ci_types.where('ref_id = ?', 110000000000000).first
      end
      cloud_ci_type.present?
    ensure
      current_account.make_current
    end

    # Check if there is diff between the account ID appended to cloud ci type
    def self.handle_cloud_ci_type(current_account, is_sandbox)
      if is_sandbox
        Sharding.select_sandbox_shard do
          Account.fetch_by_id(current_account.sandbox_account_id).make_current
          resolve_cloud_discrepancy(Account.current)
        end
      else
        resolve_cloud_discrepancy(current_account)
      end
    ensure
      current_account.make_current
    end

    def self.resolve_cloud_discrepancy(current_account)
      cloud_ci_type = current_account.ci_types.where('ref_id = ?', 110000000000000).first
      status = false
      if cloud_ci_type.present?
        cloud_ci_name = cloud_ci_type.name.split('_')
        cloud_ci_account_id = cloud_ci_name.last.to_i
        cloud_ci_name.pop
        unless cloud_ci_type.account_id.eql? cloud_ci_account_id
          cloud_ci_type.update(name: "#{cloud_ci_name.join('_').concat("_#{current_account.id}")}")
          Rails.logger.info("Cloud Discover Phase3 Azure | resolve_cloud_discrepancy | for account ID #{current_account.id}. Cloud ci type had #{cloud_ci_account_id} as account ID, updated to #{current_account.id}")
          status = true
        end
      end
      status
    end

    def self.prev_feature_check(curr_account)
      relationship_map = { 'Contains' => 'Contained By'}.freeze
      vmware_p2_relationship_type_id = relationship_map.map { |k, v| curr_account.relationship_types.where('forward_relationship in (?) AND backward_relationship in (?)', k, v).first.id }
      Rails.logger.info("Cloud Discover Phase3 Azure | prev_feature_check | Vmware phase2 Relationship type_id(s): #{vmware_p2_relationship_type_id} for account with ID: #{curr_account.id}") if vmware_p2_relationship_type_id.count == 1
      vmware_p2_relationship_type_id.count == 1
    end

    def self.cloud_discovery_phase3_azure_ref_id_duplicate_check(curr_account)
      ref_ids = [110180000000000, 110180005000000, 110190000000000, 110190005000000, 110200000000000, 110200005000000, 110210000000000, 110210005000000]
      cd_p3_azure_ci_types_exists = curr_account.ci_types.where('ref_id in (?)', ref_ids).exists?
      Rails.logger.info("Cloud Discover Phase3 Azure | cloud_discovery_phase3_azure_ref_id_duplicate_check | Overlapping cloud discovery phase3 aws ref_id(s): #{cd_p3_azure_ci_types.map { |x| x.ref_id }} for account with ID: #{curr_account.id}") if cd_p3_azure_ci_types_exists
      cd_p3_azure_ci_types_exists
    end

    def self.seed_l2_data(curr_account, has_sandbox)
      l2_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_azure_level2_data
      l2_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l2_data, curr_account)
      CloudDiscoverySeedMethods.create_ci_type(l2_data, l2_parent_hash, 2, has_sandbox, curr_account)
    end

    def self.seed_l3_data(curr_account, has_sandbox)
      l3_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_azure_level3_data
      l3_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l3_data, curr_account)
      CloudDiscoverySeedMethods.create_ci_type(l3_data, l3_parent_hash, 3, has_sandbox, curr_account)
    end

    def self.seed_cloud_field_data(curr_account, has_sandbox)
      cloud_field_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_p3_azure_field_data
      parent_types = CloudDiscoverySeedMethods.parent_types_hash(cloud_field_data, curr_account)
      CloudDiscoverySeedMethods.create_field_info(cloud_field_data, parent_types, has_sandbox, curr_account)
    end
  end
end
