# frozen_string_literal: true
module Erm
  module Migrate
    class AdvancedCloudHierarchyMigration
      include Asset::CloudDiscoveryDataConstants
      include CloudDiscoverySeedMethods

      CUSTOM_TYPE_REF_ID_INCREMENTOR = 500
      TOTAL_LEVELS = 4 # 0 to 4
      COMPUTE_REF_IDS = [CLOUD_DISCOVERY_CI_TYPES[:compute_host], CLOUD_DISCOVERY_CI_TYPES[:compute_vmware_vcenter_host], CLOUD_DISCOVERY_CI_TYPES[:compute_aws_vm], CLOUD_DISCOVERY_CI_TYPES[:compute_azure_vm], CLOUD_DISCOVERY_CI_TYPES[:compute_gcp_vm], CLOUD_DISCOVERY_CI_TYPES[:compute_vmware_vcenter_vm], CLOUD_DISCOVERY_CI_TYPES[:compute_node], CLOUD_DISCOVERY_CI_TYPES[:compute_aws_node]].freeze
      HARDWARE_REF_ID = [CLOUD_DISCOVERY_CI_TYPES[:hardware]].freeze
      COMPUTER_REF_ID = [CLOUD_DISCOVERY_CI_TYPES[:computer]].freeze
      CI_LEVEL0_COMPUTE_FIELD_COLUMNS = (CI_LEVEL0_COMPUTE_STRING_FIELD_COLUMNS.map(&:to_s)).freeze
      POSITIONS_IMPACTED_CI_LEVEL0_COMPUTE_FIELD_COLUMNS = (CI_LEVEL0_COMPUTE_STRING_FIELD_COLUMNS.map(&:to_s) - %w[string_ci_54 string_ci_55]).freeze
      CI_LEVEL1_COMPUTE_FIELD_COLUMNS = (CI_LEVEL1_COMPUTE_STRING_FIELD_COLUMNS.map(&:to_s) | ['datetime_ci_07']).freeze
      DEPRECATED_CI_TYPE_REF_IDS_TO_UPDATE = [CLOUD_DISCOVERY_CI_TYPES[:virtual_machine], CLOUD_DISCOVERY_CI_TYPES[:host], CLOUD_DISCOVERY_CI_TYPES[:vmware_vcenter_host], CLOUD_DISCOVERY_CI_TYPES[:aws_vm], CLOUD_DISCOVERY_CI_TYPES[:azure_vm], CLOUD_DISCOVERY_CI_TYPES[:gcp_vm], CLOUD_DISCOVERY_CI_TYPES[:vmware_vcenter_vm], CLOUD_DISCOVERY_CI_TYPES[:node], CLOUD_DISCOVERY_CI_TYPES[:aws_node]].freeze
      EXPECTED_COMPUTE_FIELDS_COUNT = (Asset::CloudDiscoveryDataConstants.cmdb_hardware_and_computer_fields(0, 0) +
        Asset::CloudDiscoveryDataConstants.cmdb_compute_type_aws_vm_node_fields +
        Asset::CloudDiscoveryDataConstants.cmdb_compute_type_gcp_azure_vm_fields +
        Asset::CloudDiscoveryDataConstants.cmdb_compute_type_vmware_vm_host_fields).count

      def self.execute!(args = {})
        status = false
        ActiveRecord::Base.transaction do
          status = start_migration || false
        end
        begin
          check_validations unless status
        rescue => e
          Rails.logger.error("account_id=#{Account.current.id}, message=manually rolling back, exception_message=#{e.message}, backtrace=#{e.backtrace[0, 12].join("\n\t")}")
          manual_rollback
        end
        Rails.logger.info("account_id=#{Account.current.id}, end_status=#{status}")
        status
      end

      def self.start_migration
        begin
          curr_account = Account.current
          Rails.logger.info("account_id=#{curr_account.id}, message=migration ran already for this account.") and return true if migration_ran_already?
          check_ref_id_conflict
          # Seed ci types and fields
          seed_l3_data
          seed_l4_data
          seed_l5_data
          CloudDiscoverySeedMethods.clear_sandbox_cache(curr_account) if curr_account.has_sandbox?
          seed_compute_field_data
          update_cloud_vm_host_node_ci_types_label_as_deprecated
          # Validate if properly seeded
          check_validations
          Cmdb::CiType::clear_from_cache
          true
        rescue => e
          Rails.logger.error("account_id=#{curr_account.id}, message=rolling back, exception_message=#{e.message}, backtrace=#{e.backtrace[0, 12].join("\n\t")}")
          raise ActiveRecord::Rollback
        end
      end

      def self.seed_l3_data
        curr_account = Account.current
        l3_data = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level3
        l3_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l3_data, curr_account)
        CloudDiscoverySeedMethods.create_ci_type(l3_data, l3_parent_hash, 2, curr_account.has_sandbox?, curr_account)
      end

      def self.seed_l4_data
        curr_account = Account.current
        l4_data = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level4
        l4_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l4_data, curr_account)
        CloudDiscoverySeedMethods.create_ci_type(l4_data, l4_parent_hash, 3, curr_account.has_sandbox?, curr_account)
      end

      def self.seed_l5_data
        curr_account = Account.current
        l5_data = Asset::CloudDiscoveryDataConstants.cmdb_compute_type_data_level5
        l5_parent_hash = CloudDiscoverySeedMethods.parent_types_hash(l5_data, curr_account)
        CloudDiscoverySeedMethods.create_ci_type(l5_data, l5_parent_hash, 4, curr_account.has_sandbox?, curr_account)
      end

      def self.seed_compute_field_data
        curr_account = Account.current
        seed_compute_ci_level_fields_data
        return unless curr_account.has_sandbox?
        Sharding.select_sandbox_shard do
          Account.find(curr_account.sandbox_account_id).make_current
          seed_compute_ci_level_fields_data
        ensure
          Account.reset_current_account
          curr_account.make_current
        end
      end

      def self.seed_compute_ci_level_fields_data
        curr_account = Account.current
        hardware_id = Cmdb::CiType.hardware.id
        Cmdb::CiTypeField.update_position(hardware_id, Cmdb::CmdbConstants::POSITION_INCREMENT_FOR_HARDWARE_CI_TYPE)
        max_position_hardware = fetch_max_position_for_ci_type(hardware_id)
        max_position_computer = fetch_max_position_for_ci_type(Cmdb::CiType.computer.id)
        compute_field_data_to_seed = get_compute_data_fields(max_position_hardware, max_position_computer)
        parent_types = CloudDiscoverySeedMethods.parent_types_hash(compute_field_data_to_seed, curr_account)
        CloudDiscoverySeedMethods.create_field_info(compute_field_data_to_seed, parent_types, false, curr_account)
      end

      def self.update_cloud_vm_host_node_ci_types_label_as_deprecated
        curr_account = Account.current
        update_cloud_vm_host_node_ci_types_label
        return unless curr_account.has_sandbox?
        Sharding.select_sandbox_shard do
          Account.find(curr_account.sandbox_account_id).make_current
          update_cloud_vm_host_node_ci_types_label
        ensure
          Account.reset_current_account
          curr_account.make_current
        end
      end

      def self.check_validations
        curr_account = Account.current
        validate
        return unless curr_account.has_sandbox?
        Sharding.select_sandbox_shard do
          Account.find(curr_account.sandbox_account_id).make_current
          validate
        ensure
          Account.reset_current_account
          curr_account.make_current
        end
      end

      def self.manual_rollback
        curr_account = Account.current
        rollback
        return unless curr_account.has_sandbox?
        Sharding.select_sandbox_shard do
          Account.find(curr_account.sandbox_account_id).make_current
          rollback
        ensure
          Account.reset_current_account
          curr_account.make_current
        end
      end

      def self.rollback
        begin
          ci_types(COMPUTE_REF_IDS).find_each do |ci_type|
            ci_type.update!(is_default: false)
            ci_type.destroy!
          end
          position_incremented = ci_type_fields(HARDWARE_REF_ID, POSITIONS_IMPACTED_CI_LEVEL0_COMPUTE_FIELD_COLUMNS).count
          ci_type_fields(HARDWARE_REF_ID, CI_LEVEL0_COMPUTE_FIELD_COLUMNS).find_each do |ci_type_field|
            ci_type_field.destroy!
          end
          Cmdb::CiTypeField.update_position(Cmdb::CiType.hardware.id, -position_incremented) if position_incremented > 0
          ci_type_fields(COMPUTER_REF_ID, CI_LEVEL1_COMPUTE_FIELD_COLUMNS).find_each do |ci_type_field|
            ci_type_field.destroy!
          end
          ci_types(DEPRECATED_CI_TYPE_REF_IDS_TO_UPDATE).find_each do |ci_type|
            ci_type.update!(label: ci_type.label.sub(/-deprecated$/, '')) if ci_type.label.end_with?('-deprecated')
          end
        rescue => e
          Rails.logger.error("account_id=#{Account.current.id}, message=error in manual rollback, exception_message=#{e.message}, backtrace=#{e.backtrace[0, 12].join("\n\t")}")
        end
      end

      def self.validate
        curr_account = Account.current
        #  counts: ci_types: 8, ci_type_fields: 81
        seeded_ci_types_ref_ids = ci_types(COMPUTE_REF_IDS).pluck(:ref_id)
        if seeded_ci_types_ref_ids.count < COMPUTE_REF_IDS.size
          Rails.logger.error("account_id=#{curr_account.id}, message=partially seeded ci_types, seeded_count=#{seeded_ci_types_ref_ids.count}, expected_ci_types_count = #{COMPUTE_REF_IDS.size}, seeded_ci_types_ref_ids:#{seeded_ci_types_ref_ids}")
          raise ActiveRecord::Rollback
        end
        seeded_compute_ci_types_field_count = check_total_seeded_compute_ci_types_field_count
        return unless seeded_compute_ci_types_field_count < EXPECTED_COMPUTE_FIELDS_COUNT
        Rails.logger.error("account_id=#{curr_account.id}, message=partially seeded ci_type_fields, seeded_fields_count=#{seeded_compute_ci_types_field_count}, expected_fields_count = #{EXPECTED_COMPUTE_FIELDS_COUNT}")
        raise ActiveRecord::Rollback
      end

      def self.check_total_seeded_compute_ci_types_field_count
        seeded_compute_ci_type_fields_count = ci_type_fields(COMPUTE_REF_IDS).count
        seeded_hardware_ci_type_fields_count = ci_type_fields(HARDWARE_REF_ID, CI_LEVEL0_COMPUTE_FIELD_COLUMNS).count
        seeded_computer_ci_type_fields_count = ci_type_fields(COMPUTER_REF_ID, CI_LEVEL1_COMPUTE_FIELD_COLUMNS).count
        total_seeded_compute_ci_types_field_count = seeded_compute_ci_type_fields_count + seeded_computer_ci_type_fields_count + seeded_hardware_ci_type_fields_count
        Rails.logger.info("account_id=#{Account.current.id}, message=seeded ci_types_fields, seeded_hardware_fields_count=#{seeded_hardware_ci_type_fields_count}, seeded_computer_fields_count=#{seeded_computer_ci_type_fields_count}, seeded_compute_fields_count=#{seeded_compute_ci_type_fields_count}, total_seeded_fields_count=#{total_seeded_compute_ci_types_field_count}")
        total_seeded_compute_ci_types_field_count
      end

      def self.update_cloud_vm_host_node_ci_types_label
        ci_types(DEPRECATED_CI_TYPE_REF_IDS_TO_UPDATE).find_each do |ci_type|
          ci_type.update!(label: "#{ci_type.label}-deprecated")
        end
      end
      def self.get_compute_data_fields(max_position_hardware, max_position_computer)
        # Have Combined all frozen arrays into a new array without modifying the frozen array
        compute_field_data = Asset::CloudDiscoveryDataConstants.cmdb_hardware_and_computer_fields(max_position_hardware, max_position_computer) +
          Asset::CloudDiscoveryDataConstants.cmdb_compute_type_aws_vm_node_fields +
          Asset::CloudDiscoveryDataConstants.cmdb_compute_type_gcp_azure_vm_fields +
          Asset::CloudDiscoveryDataConstants.cmdb_compute_type_vmware_vm_host_fields
        compute_field_data
      end

      def self.fetch_max_position_for_ci_type(ci_type_id)
        Cmdb::CiTypeField.where(ci_type_id: ci_type_id).maximum(:position)
      end

      def self.ci_type_fields(ref_ids, column_names = nil)
        query = Account.current.ci_type_fields.joins(:ci_type).where('ref_id in (?)', ref_ids)
        column_names.present? ? query.where('column_name in (?)', column_names) : query
      end

      def self.ci_types(ref_ids, is_default = 1)
        Account.current.ci_types.where('ref_id in (?) AND is_default = (?)', ref_ids, is_default)
      end

      def self.check_ref_id_conflict
        curr_account = Account.current
        handle_ref_id_conflict(curr_account)
        return unless curr_account.has_sandbox?
        Sharding.select_sandbox_shard do
          sb_account = Account.find(curr_account.sandbox_account_id).make_current
          handle_ref_id_conflict(sb_account)
        ensure
          Account.reset_current_account
          curr_account.make_current
        end
      end

      # moving custom asset type ref_ids to new location +500
      def self.handle_ref_id_conflict(curr_account)
        cd_ci_types = ci_types(COMPUTE_REF_IDS, 0)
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

      def self.migration_ran_already?
        curr_account = Account.current
        cd_ci_types_count = ci_types(COMPUTE_REF_IDS).count
        Rails.logger.info("account_id=#{curr_account.id}, message=seeded ci_types, seeded_ci_types_count=#{cd_ci_types_count}, expected_ci_types_count = #{COMPUTE_REF_IDS.size}")
        seeded_compute_ci_types_field_count = check_total_seeded_compute_ci_types_field_count
        (cd_ci_types_count == COMPUTE_REF_IDS.size) && (seeded_compute_ci_types_field_count == EXPECTED_COMPUTE_FIELDS_COUNT)
      end
    end
  end
end
