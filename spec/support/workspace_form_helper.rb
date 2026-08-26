# frozen_string_literal: true
# spec/support/workspace_form_helper.rb
module WorkspaceFormHelper
  def create_workspace_form(custom_fields = [], account = nil)
    account ||= Account.current

    fields = FormService::ClientFields.get_default_fields
    client_section = fields.find { |field| field[:name] == 'client_form_fields' }

    client_section[:fields] += custom_fields if client_section

    account.workspace_form.destroy if account.workspace_form.present?

    @workspace_form = account.build_workspace_form(name: 'Workspace Form', fields: fields)
    @workspace_form.save!
  end

  def sample_dropdown_choices
    [
      { id: '1', value: 'Option 1', position: 1 },
      { id: '2', value: 'Option 2', position: 2 },
      { id: '3', value: 'Option 3', position: 3 }
    ]
  end

  def build_sample_custom_fields
    [
      build_custom_number_field,
      build_custom_dropdown_field,
      build_custom_checkbox_field,
      build_custom_date_field
    ]
  end

  def build_custom_number_field
    build_custom_field(
      label: 'Custom Number',
      name: 'custom_number',
      placeholder: 'Enter a number',
      field_type: :custom_number,
      position: 2
    )
  end

  def build_custom_dropdown_field
    build_custom_field(
      label: 'Custom Dropdown',
      name: 'custom_dropdown',
      placeholder: 'Choose an option',
      field_type: :custom_dropdown,
      position: 3,
      choices: sample_dropdown_choices
    )
  end

  def build_custom_checkbox_field
    build_custom_field(
      label: 'Custom Checkbox',
      name: 'custom_checkbox',
      placeholder: '',
      field_type: :custom_checkbox,
      position: 1
    )
  end

  def build_custom_date_field
    build_custom_field(
      label: 'Custom Date',
      name: 'custom_date',
      placeholder: '',
      field_type: :custom_date,
      position: 10,
      field_options: { date_only: true }
    )
  end

  def teardown_workspace_form
    Account.current.contact_fields.destroy_all
    Account.current.workspace_form&.destroy
  end

  def create_multiple_contact_fields
    field_data = custom_field_data
    user_field_group = find_or_create_user_field_group

    field_data.each do |field_attrs|
      field = create_contact_field(field_attrs, user_field_group)
      next unless field.save

      create_choices(field, field_attrs[:choices]) if field.field_type == :custom_dropdown && field_attrs[:choices]
    end
  end

  def build_custom_field(label:, name:, placeholder:, field_type:, position:, choices: [], field_options: {})
    {
      label: label,
      name: name,
      column_name: 'default',
      placeholder: placeholder,
      type: FormService::ClientFields::FIELD_TYPE_TO_FORMSERV_TYPE_MAP[field_type],
      default: false,
      required: false,
      custom: true,
      editable: true,
      position: position,
      deleted: false,
      visible: true,
      choices: choices,
      field_options: field_options
    }.compact
  end

  def custom_field_data
    [
      { name: 'custom_text_1', label: 'Custom Text', field_type: :custom_text, position: 21 },
      { name: 'custom_dropdown_1', label: 'Custom Dropdown', field_type: :custom_dropdown, position: 22, choices: ['Option 1', 'Option 2', 'Option 3'] },
      { name: 'custom_checkbox_1', label: 'Custom Checkbox', field_type: :custom_checkbox, position: 24 },
      { name: 'custom_date_1', label: 'Custom Date', field_type: :custom_date, position: 25 }
    ]
  end

  def find_or_create_user_field_group
    UserFieldGroup.find_or_create_by!(
      label: 'Default Group',
      account_id: Account.current.id,
      form_id: Account.current.contact_form.id
    ) do |group|
      group.visibility = UserFieldGroup.visibilities[:all_admins]
    end
  end

  def create_contact_field(field_attrs, user_field_group)
    contact_field = Account.current.contact_fields.new(
      name: field_attrs[:name],
      label: field_attrs[:label],
      field_type: field_attrs[:field_type],
      position: field_attrs[:position],
      column_name: 'default',
      contact_form_id: Account.current.contact_form.id,
      user_field_group_id: user_field_group.id,
      required_for_agent: 0,
      visible_in_portal: 0,
      editable_in_portal: 0,
      editable_in_signup: 0,
      required_in_portal: 0
    )
    Account.current.contact_form.clear_contact_fields_cache
    contact_field
  end

  def create_choices(field, choices)
    index = 0
    while index < choices.length
      choice_label = choices[index]
      ContactFieldChoice.create!(
        value: choice_label,
        position: index,
        contact_field_id: field.id,
        account_id: Account.current.id
      )
      index += 1
    end
  end
end
