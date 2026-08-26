# frozen_string_literal: true
module Seeds
  module Helper
    module ContactFields
      NEW_USER_FIELD_GROUP_LABELS = ['Basic Information', 'Additional Information'].freeze

      def seed
        contact_form = seed_contact_form
        seed_user_field_groups(contact_form)
        seed_contact_fields(contact_form)
      end

      def seed_contact_form
        ContactForm.seed(:account_id) do |s|
          s.account_id = current_account.id
          s.active = ::Workspace::ACTIVE_STATE
        end
      end

      def default_contact_fields
        default_groups = UserFieldGroup.where(label: NEW_USER_FIELD_GROUP_LABELS)
        basic_information_group = default_groups.find { |group| group.label == NEW_USER_FIELD_GROUP_LABELS[0] }
        additional_information_group = default_groups.find { |group| group.label == NEW_USER_FIELD_GROUP_LABELS[1] }
        [
          { name: 'first_name',
            label: 'First Name',
            required_for_agent: true,
            visible_in_portal: true,
            editable_in_portal: true,
            editable_in_signup: true,
            required_in_portal: true,
            user_field_group_id: basic_information_group.id },

          { name: 'last_name',
            label: 'Last Name',
            required_for_agent: false,
            visible_in_portal: true,
            editable_in_portal: true,
            editable_in_signup: true,
            required_in_portal: false,
            user_field_group_id: basic_information_group.id },

          { name: 'job_title',
            label: 'Title',
            visible_in_portal: true,
            editable_in_portal: true,
            user_field_group_id: basic_information_group.id },

          { name: 'email',
            label: 'Email',
            required_for_agent: true,
            visible_in_portal: true,
            editable_in_portal: false,
            editable_in_signup: true,
            required_in_portal: true,
            user_field_group_id: additional_information_group.id },

          { name: 'phone',
            label: 'Work Phone',
            visible_in_portal: true,
            editable_in_portal: true,
            user_field_group_id: basic_information_group.id },

          { name: 'mobile',
            label: 'Mobile Phone',
            visible_in_portal: true,
            editable_in_portal: true,
            user_field_group_id: basic_information_group.id },

          { name: 'department',
            label: 'Department',
            visible_in_portal: false,
            user_field_group_id: additional_information_group.id },

          { name: 'department_head',
            label: 'Can see all tickets from associated departments',
            user_field_group_id: additional_information_group.id },

          { name: 'change_department_head',
            label: 'Can see all changes from this department',
            user_field_group_id: additional_information_group.id },

          { name: 'reporting_manager',
            label: 'Reporting Manager',
            user_field_group_id: additional_information_group.id },

          { name: 'address',
            label: 'Address',
            user_field_group_id: additional_information_group.id },

          { name: 'time_zone',
            label: 'Time Zone',
            visible_in_portal: true,
            editable_in_portal: true,
            user_field_group_id: basic_information_group.id },

          { name: 'time_format',
            label: 'Time Format',
            visible_in_portal: true,
            editable_in_portal: true,
            user_field_group_id: additional_information_group.id },

          { name: 'language',
            label: 'Language',
            visible_in_portal: true,
            editable_in_portal: true,
            user_field_group_id: basic_information_group.id },

          { name: 'vip_user',
            label: 'Mark as VIP',
            user_field_group_id: additional_information_group.id },

          { name: 'location_id',
            label: 'Location',
            visible_in_portal: true,
            editable_in_portal: true,
            user_field_group_id: additional_information_group.id },

          { name: 'description',
            label: 'Background Information',
            user_field_group_id: additional_information_group.id }
        ]
      end

      def seed_user_field_groups(contact_form)
        user_field_groups_attributes = NEW_USER_FIELD_GROUP_LABELS.map do |label|
          {
            account_id: current_account.id,
            label: label,
            name: "fg_#{label.strip.gsub(/\s/, '_').downcase}".squeeze('_'),
            visibility: UserFieldGroup.visibilities[:all_admins],
            form_id: contact_form.id,
            default: true,
            api_name: UserFieldGroup.api_name_formator(label),
            created_by: User.current&.id,
            updated_by: User.current&.id,
            created_at: Time.current,
            updated_at: Time.current
          }
        end

        UserFieldGroup.import user_field_groups_attributes, validate: false, callbacks: false, on_duplicate_key_update: [:label, :name]
      end

      def seed_contact_fields(contact_form)
        contact_fields = []
        i = 0
        length = contact_fields_data.length
        while i < length
          f = contact_fields_data[i]
          field = ContactField.new(
            name: f[:name],
            label: f[:label],
            label_in_portal: f[:label],
            field_type: :"default_#{f[:name]}",
            position: (f[:position] || i + 1),
            required_for_agent: f[:required_for_agent] || false,
            visible_in_portal: f[:visible_in_portal] || false,
            editable_in_portal: f[:editable_in_portal] || false,
            editable_in_signup: f[:editable_in_signup] || false,
            required_in_portal: f[:required_in_portal] || false,
            api_name: f[:name],
            user_field_group_id: f[:user_field_group_id]
          )
          field.contact_form_id = contact_form.id
          field.column_name = 'default'
          field.created_by = User.current&.id
          field.updated_by = User.current&.id
          contact_fields << field
          i += 1
        end
        ContactField.import! contact_fields, validate: false, on_duplicate_key_update: [:name]
      end
    end
  end
end
