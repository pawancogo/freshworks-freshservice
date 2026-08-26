# frozen_string_literal: true
module Erm::Migrate
  class VmwareVcenterImage
    include Asset::CloudDiscoveryDataConstants
    include CloudDiscoverySeedMethods
    def self.execute!(args = {})
      curr_account = Account.current
      ActiveRecord::Base.transaction do
        begin
          Rails.logger.info("VMware VCenter Image | Cloud CI type does not exist | for account ID #{curr_account.id}") && (return false) unless check_cloud_type(curr_account)
          handle_cloud_ci_type(curr_account, curr_account.has_sandbox?)
          Rails.logger.info("VMware VCenter Image | Cloud Discovery Phase-2 is not enabled or image ref_id is not present or CMDB feature is not available | for account ID #{curr_account.id}") && (return false) unless prev_feature_check(curr_account)
          Rails.logger.info("VMware VCenter Image | VMware VCenter Image is enabled or Overlapping vmware image ref_id | for account ID #{curr_account.id}") && (return false) if vmware_image_feature_check(curr_account)
          Rails.logger.info("VMware VCenter Image | is sandbox account #{curr_account.is_sandbox?} | for account ID #{curr_account.id}")
          # has_sandbox = curr_account.has_sandbox?
          seed_l3_data(curr_account, curr_account.has_sandbox?)
          CloudDiscoverySeedMethods.clear_sandbox_cache(curr_account) if curr_account.has_sandbox?
          seed_cloud_field_data(curr_account, curr_account.has_sandbox?)
          true
        rescue => e
          Rails.logger.error("VMware VCenter Image | Failed start_migration | Rolling back for account ID #{curr_account.id} Exception message: #{e.message} Backtrace: #{e.backtrace[0, 12].join("\n\t")}")
          (raise ActiveRecord::Rollback) && (return false)
        end
      end
    end

    private

    def self.check_cloud_type(curr_account)
      main_cloud_status = cloud_exists?(curr_account, false)
      Rails.logger.info("VMware VCenter Image | check_cloud_type | for account ID #{curr_account.id}. main_cloud_status is #{main_cloud_status}")
      if curr_account.has_sandbox?
        sb_cloud_status = cloud_exists?(curr_account, true)
        main_cloud_status = (main_cloud_status.eql?(true) && sb_cloud_status.eql?(true)) ? true : false
        Rails.logger.info("VMware VCenter Image | check_cloud_type | for account ID #{curr_account.id}. main_cloud_status is #{main_cloud_status}. #{curr_account.sandbox_account_id}:#{sb_cloud_status}")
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
          # ActiveRecord::Base.connection.execute("update cmdb_ci_types set name='#{cloud_ci_name.join('_').concat("_#{current_account.id}")}' where account_id=#{current_account.id} AND id=#{cloud_ci_type.id}")
          Rails.logger.info("VMware VCenter Image | resolve_cloud_discrepancy | for account ID #{current_account.id}. Cloud ci type had #{cloud_ci_account_id} as account ID, updated to #{current_account.id}")
          status = true
        end
      end
      status
    end

    def self.prev_feature_check(curr_account)
      image_ci_types = curr_account.ci_types.where('ref_id = ?', 110060000000000)
      Rails.logger.info("VMware VCenter Image | image_ci_types is present: #{image_ci_types.present?} | for account ID #{curr_account.id}")
      Rails.logger.info("VMware VCenter Image | CMDB feature for account ID #{curr_account.id}  is available: #{curr_account.features_included?(:cmdb)} | for account ID #{curr_account.id}")
      image_ci_types.present? && curr_account.features_included?(:cmdb)
    end

    def self.vmware_image_feature_check(curr_account)
      vmware_image_ci_types = curr_account.ci_types.where('ref_id = ?', 110060015000000)
      Rails.logger.info("VMware VCenter Image | Overlapping vmware image ref_id is #{vmware_image_ci_types.first.ref_id } | for account ID #{curr_account.id} ") if vmware_image_ci_types.count >= 1
      vmware_image_ci_types.count >= 1
    end

    def self.seed_l3_data(curr_account, has_sandbox)
      l3_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_vmware_image_level3_data
      l3_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l3_data, curr_account)
      CloudDiscoverySeedMethods.create_ci_type(l3_data, l3_parent_hash, 3, has_sandbox, curr_account)
    end

    def self.seed_cloud_field_data(curr_account, has_sandbox)
      cloud_field_data = Asset::CloudDiscoveryDataConstants.cmdb_cd_vmware_image_field_data
      parent_types = CloudDiscoverySeedMethods.parent_types_hash(cloud_field_data, curr_account)
      CloudDiscoverySeedMethods.create_field_info(cloud_field_data, parent_types, has_sandbox, curr_account)
    end
  end
end
