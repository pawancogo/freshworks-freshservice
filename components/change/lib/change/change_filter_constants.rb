# frozen_string_literal: true
module Change
  module ChangeFilterConstants
    include Itil::ItilFilterConstants
    extend self

    def custom_fields_tables_scope_map
      {
        'lf_bigint' => 'itil_change_additional_data.',
        'string_ch' => 'itil_change_cust_fields.',
        'datetime_ch' => 'itil_change_cust_fields.',
        'long_ch' => 'itil_change_cust_fields.',
        'decimal_ch' => 'itil_change_cust_fields.',
        'boolean_ch' => 'itil_change_cust_fields.',
        'gf' => 'itil_change_additional_data.',
        'mscf' => 'helpdesk_ticket_ms_values.'
      }.deep_freeze
    end

    def change_conditional_fields
      @change_conditional_fields ||= %w(change_type risk approval_status change_window_id).freeze
    end

    def default_conditional_fields
      @default_conditional_fields ||= change_conditional_fields + itil_conditional_fields
    end

    def adv_default_conditional_fields
      @common_fields ||= %w(requester_vip requester_location_id requester_dept_ids requester_requester_group_ids updated_at due_by_date)
      if Account.current.itam_powered_from_device42?
        advanced_itam_fields = %w(associated_itam_ci_managed_by_groups associated_itam_ci_managed_bys associated_itam_category associated_itam_asset_types associated_itam_device_types associated_itam_device_physicalsubtypes associated_itam_device_virtualsubtypes associated_itam_resource_types associated_itam_assets associated_itam_devices associated_itam_resources impacted_itam_services_managed_by_groups impacted_itam_services_managed_bys impacted_itam_business_services_types impacted_itam_business_services)
        default_conditional_fields | (@common_fields + advanced_itam_fields)
      else
        native_itam_fields = %w(associated_assets associated_assets_types associated_asset_managed_bys associated_asset_managed_by_groups services services_types services_managed_bys services_managed_by_groups)
        default_conditional_fields | (@common_fields + native_itam_fields)
      end
    end

    def custom_conditional_field_types
      @custom_conditional_field_types ||= itil_conditional_field_types + %w(custom_lookup).freeze
    end

    def adv_custom_conditional_field_types
      @adv_custom_conditional_field_types ||= custom_conditional_field_types + %w(custom_number custom_decimal custom_multi_select_dropdown custom_multi_lookup).freeze
    end

    def evaluate_on_options
      @evaluate_on_options ||= %w(requester associated_assets services).freeze
    end

    def evaluate_on_options_with_itam_fields
      @evaluate_on_options_with_itam_fields ||= %w(requester associated_inventory impacted_itam_services).freeze
    end

    def itam_fields_to_ignore # values for these fields will be set in frontend
      %w(associated_itam_devices associated_itam_device_physicalsubtypes associated_itam_assets associated_itam_asset_types associated_itam_resources impacted_itam_business_services impacted_itam_business_services_types).freeze
    end
  end
end
