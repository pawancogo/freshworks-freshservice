# frozen_string_literal: true
module StrongParams
  module User
    private

    def accessible_permit_keys
      contact_default_and_custom_fields |
        [
          :name, :image_avatar_data, :change_department_head, :department_head,
          department_users_permit_keys, avatar_attributes: avatar_permit_keys,
          user_emails_attributes: user_emails_permit_keys, privileges: [], workload_configs_attributes: workload_config_permit_keys
        ]
    end

    def contact_default_and_custom_fields
      AgentConstants::USER_DEFAULT_FIELDS | ['custom_field' => custom_fields]
    end

    def agent_permit_keys
      contact_default_and_custom_fields |
        [
          :occasional, :scoreboard_level_id, :signature_html, :user_id,
          :observer_list, :group_list, :shortcuts_enabled, :available,
          :ticket_permission, :business_calendar_id, :ember_ticket_enabled,
          :skip_agent_create_admin_email, :workspace_id,
          :work_schedule_id, :license_type, :api_name, :user_attributes, :observer_of,
          :agent_groups_attributes, :member_of, :department_ids, :belongs_to_workspace_ids, :classic_ui_enabled
        ]
    end

    def contact_permit_keys
      fields = [:tags, :delta, :tag_names]
      fields |= [:id] if action_name.eql?('update_description_and_tags')
      fields
    end

    def custom_fields
      custom_fields = (!Account.current.old_sandbox?) ? current_account.contact_form.all_custom_contact_fields : current_account.contact_form.custom_contact_fields
      @name_mapping = CustomFieldDecorator.name_mapping(custom_fields)
      @name_mapping.empty? ? [nil] : @name_mapping.keys
    end

    def user_emails_permit_keys
      %i(email primary_role _destroy id)
    end

    def department_users_permit_keys
      department_users = params[permit_cname].dig(:department_users_attributes)
      return [department_users_attributes: {}] if department_users.is_a?(Hash) && department_users.length == 0
      return [:department_users_attributes] if department_users.blank?
      field = department_users.dig(:department_id)&.kind_of?(Array) ? [department_id: []] : [:department_id]
      [department_users_attributes: field]
    end

    def workload_config_permit_keys
      %i(load_limit module_name)
    end

    def avatar_permit_keys
      fields = [:content]
      fields |= [:id, :_destroy]
      fields
    end

    def permit_cname
      :user
    end
  end
end
