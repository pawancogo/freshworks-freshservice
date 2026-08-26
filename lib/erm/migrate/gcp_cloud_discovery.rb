# frozen_string_literal: true
module Erm
  module Migrate
    class GcpCloudDiscovery
      include Asset::CloudDiscoveryDataConstants
      include CloudDiscoverySeedMethods

      CUSTOM_TYPE_REF_ID_INCREMENTOR = 500
      TOTAL_LEVELS = 4 # 0 to 4
      GCP_REF_IDS = [110010035000000, 110020035000000, 110060020000000, 110070015000000, 110080015000000, 110110015000000, 110120015000000, 110150010000000, 110130015000000, 110140015000000] # List of all GCP ref ids
      GCP_PARENT_REF_IDS = [110010000000000, 110020000000000, 110060000000000, 110080000000000, 110130000000000, 110140000000000, 110120000000000, 110110000000000, 110070000000000, 110150000000000] # all parent ref ids for GCP asset types

      def self.execute!
        curr_account = Account.current
        status = false
        ActiveRecord::Base.transaction do
          status = start_migration(curr_account)
        end
        Rails.logger.info("account_id=#{curr_account.id}, end_status=#{status}")
        status
      end

      private

      def self.start_migration(curr_account)
        begin
          Rails.logger.info("account_id=#{curr_account.id}, message=all/some dependent asset types not present") and return false unless dependent_asset_types_present?(curr_account)
          Rails.logger.info("account_id=#{curr_account.id}, message=migration ran already for this account.") and return if migration_ran_already?(curr_account)
          has_sandbox = curr_account.has_sandbox?
          check_ref_id_conflict(curr_account, has_sandbox)
          # Seed ci types and fields
          seed_l3_data(curr_account, has_sandbox)
          CloudDiscoverySeedMethods.clear_sandbox_cache(curr_account) if has_sandbox
          seed_cloud_field_data(curr_account, has_sandbox)
          # Validate if properly seeded
          validate(curr_account)
          enable_sandbox_flag(curr_account) if curr_account.has_sandbox?
          true
        rescue => e
          Rails.logger.error("account_id=#{curr_account.id}, message=rolling back, exception_message=#{e.message}, backtrace=#{e.backtrace[0, 12].join("\n\t")}")
          raise ActiveRecord::Rollback
        end
      end

      def self.enable_sandbox_flag(curr_account)
        Sharding.select_sandbox_shard do
          Account.fetch_by_id(curr_account.sandbox_account_id).make_current
        ensure
          Account.reset_current_account
        end
        curr_account.make_current
      end

      def self.seed_l3_data(curr_account, has_sandbox)
        l3_data = Asset::CloudDiscoveryDataConstants.cmdb_gcp_level3_data
        l3_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l3_data, curr_account)
        CloudDiscoverySeedMethods.create_ci_type(l3_data, l3_parent_hash, 3, has_sandbox, curr_account)
      end

      def self.seed_cloud_field_data(curr_account, has_sandbox)
        cloud_field_data = Asset::CloudDiscoveryDataConstants.cmdb_gcp_field_data
        parent_types = CloudDiscoverySeedMethods.parent_types_hash(cloud_field_data, curr_account)
        CloudDiscoverySeedMethods.create_field_info(cloud_field_data, parent_types, has_sandbox, curr_account)
      end

      def self.validate(curr_account)
        # GCP counts: ci_types: 10, ci_type_fields: 51
        seeded_ci_types = curr_account.ci_types.where('ref_id in (?)', GCP_REF_IDS)
        Rails.logger.error("account_id=#{curr_account.id}, message=partially seeded ci_types, seeded_count=#{seeded_ci_types.count}") && (raise ActiveRecord::Rollback) if seeded_ci_types.count < GCP_REF_IDS.size
        seeded_ci_type_fields = curr_account.ci_type_fields.joins("INNER JOIN `cmdb_ci_types` on `cmdb_ci_type_fields`.`ci_type_id` = `cmdb_ci_types`.`id` AND `cmdb_ci_type_fields`.`account_id` = `cmdb_ci_types`.`account_id`").where('ref_id in (?)', GCP_REF_IDS)
        Rails.logger.error("account_id=#{curr_account.id}, message=partially seeded ci_type_fields, seeded_fields_count=#{seeded_ci_type_fields.count}") && (raise ActiveRecord::Rollback) if seeded_ci_type_fields.count < Asset::CloudDiscoveryDataConstants.cmdb_gcp_field_data.size
      end

      def self.check_ref_id_conflict(curr_account, has_sandbox)
        handle_ref_id_conflict(curr_account)
        return unless has_sandbox
        Sharding.select_sandbox_shard do
          sb_account = Account.fetch_by_id(curr_account.sandbox_account_id).make_current
          handle_ref_id_conflict(sb_account)
        ensure
          Account.reset_current_account
        end
        curr_account.make_current
      end

      # moving custom asset type ref_ids to new location +500
      def self.handle_ref_id_conflict(curr_account)
        cd_ci_types = curr_account.ci_types.where('ref_id in (?) AND is_default = 0', GCP_REF_IDS)
        return if cd_ci_types.blank?
        cd_ci_types_ref_ids = cd_ci_types.map { |x| x.ref_id }
        Rails.logger.info("account_id=#{curr_account.id}, message=overlapping ref_id(s) detected, ref_id=#{cd_ci_types_ref_ids}")
        Cmdb::CiType.ci_type_subtree_with_ref_id(cd_ci_types_ref_ids).each do |ci_type|
          Rails.logger.info("ci_type: #{ci_type.id}, #{ci_type.name}, #{ci_type.ref_id}")
          ci_type.ref_id = ci_type.ref_id + changed_custom_ci_type_ref_id(ci_type)
          ci_type.save!
        end
        Cmdb::CiType::clear_from_cache
      end

      def self.changed_custom_ci_type_ref_id(ci_type)
        CUSTOM_TYPE_REF_ID_INCREMENTOR * (10**(3 * (TOTAL_LEVELS - ci_type.ancestry_depth)))
      end

      def self.dependent_asset_types_present?(curr_account)
        curr_account.ci_types.where('ref_id in (?) AND is_default = 1', GCP_PARENT_REF_IDS).count == GCP_PARENT_REF_IDS.size
      end

      def self.migration_ran_already?(curr_account)
        cd_ci_types = curr_account.ci_types.where('ref_id in (?) AND is_default = 1', GCP_REF_IDS)
        cd_ci_types.present? && (cd_ci_types.count == GCP_REF_IDS.size)
      end
    end
  end
end
