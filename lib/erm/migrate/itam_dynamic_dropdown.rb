# frozen_string_literal: true
module Erm
  module Migrate
    class ItamDynamicDropdown
      @field_types = %w(default_region default_cd_availability_zone default_cd_instance_type default_physical_subtype)
      @instance_type_top_choices = Cmdb::StaticDropDownField::INSTANCE_TYPE_TOP_50
      @cloud_ref_ids = [Cmdb::CmdbConstants::CI_TYPES[:cloud], Cmdb::CmdbConstants::CI_TYPES[:virtual_machine]] # cloud and virtual machine
      @hardware_ref_ids = [Cmdb::CmdbConstants::CI_TYPES[:hardware], Cmdb::CmdbConstants::CI_TYPES[:computer]] # hardware and computer

      def self.migrate
        ActiveRecord::Base.transaction do
          begin
            # cloud fields: region, az and instance type
            get_dropdown_fields(@cloud_ref_ids).each do |field|
              seed_choices(field, 'cloud')
              remove_field_choices(field)
            end

            # hardware fields: region, az, instance type and physical subtype
            if Account.current.advanced_cloud_hierarchy_migration?
              get_dropdown_fields(@hardware_ref_ids).each do |field|
                seed_choices(field, 'hardware')
                remove_field_choices(field)
              end
            end
            Account.current.enable_itam_dynamic_dropdown!
          rescue => e
            Rails.logger.error("account_id=#{Account.current.id}, exception_message=#{e.message}, exception_backtrace=#{e.backtrace}")
            raise ActiveRecord::Rollback
          end
        end

      end

      def self.get_dropdown_fields(ref_ids)
        Account.current.ci_type_fields.joins(:ci_type).where('cmdb_ci_types.ref_id IN (?) AND cmdb_ci_type_fields.field_type IN (?) AND cmdb_ci_type_fields.col_type=?', ref_ids, @field_types, 'dropdown')
      end

      def self.seed_choices(field, type)
        # type = cloud/hardware
        # Seed picklist values
        case field.field_type
        when 'default_cd_instance_type'
          selection_field = (type == 'cloud') ? 'string_ci_02' : 'string_ci_55' # instance type is under same table, but different column for cloud & hardware
          seed_choices_values(field, (@instance_type_top_choices + currently_used_dropdown_choices(selection_field, type)).uniq)
        when 'default_region'
          seed_choices_values(field, Cmdb::StaticDropDownField::REGIONS.uniq)
        when 'default_cd_availability_zone'
          seed_choices_values(field, Cmdb::StaticDropDownField::AZ_LIST.uniq)
        when 'default_physical_subtype'
          seed_choices_values(field, Cmdb::StaticDropDownField::PHYSICAL_SUBTYPE.uniq)
        else
          Rails.logger.info("account_id=#{Account.current.id}, message=unknown field type, field_type=#{field.field_type}")
        end
      end

      def self.remove_field_choices(field)
        field.update!(field_options: nil) # remove static_choices: true
      end

      def self.seed_choices_values(field, choices)
        Rails.logger.info("account_id=#{Account.current.id}, choice_count=#{choices.size}")
        choices.each_with_index do |choice, index|
          choice_info = field.picklist_values.new(value: choice, position: index + 1)
          choice_info.save!
        end
      end

      def self.currently_used_dropdown_choices(selection_field, type)
        cloud_vm_ref_ids = [Cmdb::CmdbConstants::CI_TYPES[:virtual_machine], Cmdb::CmdbConstants::CI_TYPES[:aws_vm], Cmdb::CmdbConstants::CI_TYPES[:azure_vm], Cmdb::CmdbConstants::CI_TYPES[:gcp_vm], Cmdb::CmdbConstants::CI_TYPES[:vmware_vcenter_vm]]
        compute_vm_ref_ids = [Cmdb::CmdbConstants::CI_TYPES[:compute_aws_vm], Cmdb::CmdbConstants::CI_TYPES[:compute_azure_vm], Cmdb::CmdbConstants::CI_TYPES[:compute_gcp_vm], Cmdb::CmdbConstants::CI_TYPES[:compute_vmware_vcenter_vm]]
        ref_ids = (type == 'cloud') ? cloud_vm_ref_ids : compute_vm_ref_ids
        Cmdb::CiLevel_1Field.select(selection_field).joins(config_item: :ci_type).where('cmdb_ci_types.account_id = ? AND cmdb_ci_types.ref_id IN (?)', Account.current.id, ref_ids).distinct.map { |values| values.safe_send(selection_field) }.reject(&:nil?)
      end
    end
  end
end
