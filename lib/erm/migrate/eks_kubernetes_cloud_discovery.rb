# frozen_string_literal: true
module Erm
  module Migrate
    class EksKubernetesCloudDiscovery
      include Asset::CloudDiscoveryDataConstants
      include CloudDiscoverySeedMethods

      CUSTOM_TYPE_REF_ID_INCREMENTOR = 500
      TOTAL_LEVELS = 4 # 0 to 4
      EKS_K8S_REF_IDS = [110220000000000, 110220005000000, 110230000000000, 110230005000000, 110240000000000, 110240005000000, 110250000000000, 110250005000000, 110260000000000, 110260005000000, 110270000000000, 110270005000000, 110280000000000, 110280005000000, 110290000000000, 110290005000000, 110300000000000, 110300005000000, 110310000000000, 110310005000000, 110320000000000, 110320005000000] # List of all K8s ref ids

      def self.execute!
        curr_account = Account.current
        has_sandbox = curr_account.has_sandbox?
        status = false
        ActiveRecord::Base.transaction do
          status = start_migration(curr_account)
        end
        begin
          check_validations(curr_account, has_sandbox) if status == false
        rescue => e
          Rails.logger.error("account_id=#{curr_account.id}, message=manually rolling back, exception_message=#{e.message}, backtrace=#{e.backtrace[0, 12].join("\n\t")}")
          manual_rollback(curr_account, has_sandbox)
        end
        Rails.logger.info("account_id=#{curr_account.id}, end_status=#{status}")
        status
      end

      private

      def self.start_migration(curr_account)
        begin
          Rails.logger.info("account_id=#{curr_account.id}, message=migration ran already for this account.") and return if migration_ran_already?(curr_account)
          has_sandbox = curr_account.has_sandbox?
          check_ref_id_conflict(curr_account, has_sandbox)
          # Seed ci types and fields
          seed_l2_data(curr_account, has_sandbox)
          seed_l3_data(curr_account, has_sandbox)
          CloudDiscoverySeedMethods.clear_sandbox_cache(curr_account) if has_sandbox
          seed_cloud_field_data(curr_account, has_sandbox)
          # Validate if properly seeded
          check_validations(curr_account, has_sandbox)
          Cmdb::CiType::clear_from_cache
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

      def self.seed_l2_data(curr_account, has_sandbox)
        l2_data = Asset::CloudDiscoveryDataConstants.cmdb_kubernetes_level2_data
        l2_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l2_data, curr_account)
        CloudDiscoverySeedMethods.create_ci_type(l2_data, l2_parent_hash, 2, has_sandbox, curr_account)
      end

      def self.seed_l3_data(curr_account, has_sandbox)
        l3_data = Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_level3_data
        l3_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l3_data, curr_account)
        CloudDiscoverySeedMethods.create_ci_type(l3_data, l3_parent_hash, 3, has_sandbox, curr_account)
      end

      def self.seed_cloud_field_data(curr_account, has_sandbox)
        cloud_field_data = Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_field_data
        parent_types = CloudDiscoverySeedMethods.parent_types_hash(cloud_field_data, curr_account)
        CloudDiscoverySeedMethods.create_field_info(cloud_field_data, parent_types, has_sandbox, curr_account)
      end

      def self.check_validations(curr_account, has_sandbox)
        validate(curr_account)
        return unless has_sandbox
        Sharding.select_sandbox_shard do
          sb_account = Account.fetch_by_id(curr_account.sandbox_account_id).make_current
          validate(sb_account)
        ensure
          Account.reset_current_account
        end
        curr_account.make_current
      end

      def self.manual_rollback(curr_account, has_sandbox)
        rollback(curr_account)
        return unless has_sandbox
        Sharding.select_sandbox_shard do
          sb_account = Account.fetch_by_id(curr_account.sandbox_account_id).make_current
          rollback(sb_account)
        ensure
          Account.reset_current_account
        end
        curr_account.make_current
      end

      def self.rollback(curr_account)
        curr_account.ci_types.where('ref_id in (?)', EKS_K8S_REF_IDS).each do |ci_type|
          ci_type.update!(is_default: false)
          ci_type.destroy!
        end
      end

      def self.validate(curr_account)
        # K8S counts: ci_types: 22, ci_type_fields: 93
        seeded_ci_types_ref_ids = curr_account.ci_types.where('ref_id in (?)', EKS_K8S_REF_IDS).pluck(:ref_id)
        Rails.logger.error("account_id=#{curr_account.id}, message=partially seeded ci_types, seeded_count=#{seeded_ci_types_ref_ids.count}, seeded_ci_types_ref_ids:#{seeded_ci_types_ref_ids}") && (raise ActiveRecord::Rollback) if seeded_ci_types_ref_ids.count != 0 && seeded_ci_types_ref_ids.count < EKS_K8S_REF_IDS.size
        seeded_ci_type_fields_count = curr_account.ci_type_fields.joins(:ci_type).where('ref_id in (?)', EKS_K8S_REF_IDS).count
        Rails.logger.error("account_id=#{curr_account.id}, message=partially seeded ci_type_fields, seeded_fields_count=#{seeded_ci_type_fields_count}") && (raise ActiveRecord::Rollback) if seeded_ci_type_fields_count != 0 && seeded_ci_type_fields_count < Asset::CloudDiscoveryDataConstants.cmdb_eks_kubernetes_field_data.size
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
        cd_ci_types = curr_account.ci_types.where('ref_id in (?) AND is_default = 0', EKS_K8S_REF_IDS)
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

      def self.migration_ran_already?(curr_account)
        cd_ci_types = curr_account.ci_types.where('ref_id in (?) AND is_default = 1', EKS_K8S_REF_IDS)
        cd_ci_types.present? && (cd_ci_types.count == EKS_K8S_REF_IDS.size)
      end
    end
  end
end
