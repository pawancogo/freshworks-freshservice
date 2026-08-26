# frozen_string_literal: true
module StrongParams
  module Contract
    private

    def accessible_permit_keys
      return current_data_permit_keys if submit_for_renewal?
      contract_items_keys = if Account.current.itam_powered_from_device42?
        %i[asset_ids device_ids resource_ids]
      else
        %i[item_ids]
      end
      keys = [
        :name, :contract_id, :contract_type, :vendor_id, :description_html, :notify_expiry, :notify_before, :group_id, :workspace_id,
        :application_id, :license_type, :auto_renew, :billing_cycle, to_emails_permit_key,
        current_data_attributes: current_data_permit_keys,
        contract_items_attributes: contract_items_keys, attachments: [:content, :resource, :description]
      ]
      keys |= [:d42_vendor_id, :d42_application_id] if Account.current.itam_powered_from_device42?
      keys
    end

    def current_data_permit_keys
      permit_keys = [:approver_id, :cost, :start_date, :end_date, :cntr_type, :license_count, :license_key, renewal_items_attributes: renewal_items_permit_keys]
      permit_keys |= [custom_field: custom_field_names] if permit_custom_fields_keys?
      return permit_keys | [:renewal_type] if submit_for_renewal?
      return permit_keys if create?
      permit_keys | [:id]
    end

    def permit_custom_fields_keys?
      cf_params = submit_for_renewal? ? params[permit_cname].dig(:custom_field) : params[permit_cname].dig(:current_data_attributes, :custom_field)
      ParamsHelper.hash_like?(cf_params)
    end

    def custom_field_name_mapping
      @name_mapping ||= cust_field_name_mapping(custom_fields) || {}
    end

    def cust_field_name_mapping(fields)
      fields.each_with_object({}) { |cf, hash| hash[cf.name] = cf.default_field? ? cf : cf.name } if fields.present?
    end

    def custom_field_names
      custom_field_name_mapping.values
    end

    def renewal_items_permit_keys
      permit_keys = [:name, :item_count, :cost, :pricing_model, :comments]
      return permit_keys if create?
      permit_keys | [:id, :_destroy]
    end

    def to_emails_permit_key
      params[permit_cname][:to_emails]&.kind_of?(Array) ? [to_emails: []] : [:to_emails]
    end
  end
end
