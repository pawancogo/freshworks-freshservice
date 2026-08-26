# frozen_string_literal: true

# Shared helpers for bulk import API controller specs (components/bulk_import).
module BulkImportSpecHelpers
  # When for_agent_portal is true, an existing field that is not editable in the agent portal is ignored, so a new agent-visible field can be created.
  def ensure_bulk_custom_contact_field!(account, for_agent_portal: false)
    cf = eligible_bulk_custom_contact_field(account, for_agent_portal)
    return cf if cf.present?

    ufg = account.contact_form.user_field_groups.first
    raise 'contact form has no user field group' if ufg.blank?

    col = next_free_bulk_import_cf_str_column(account)
    raise 'no free cf_strNN column for custom field' if col.blank?

    max_pos = account.contact_form.contact_fields.maximum(:position).to_i

    FactoryBot.create(:contact_field,
      account_id: account.id,
      contact_form_id: account.contact_form.id,
      user_field_group_id: ufg.id,
      column_name: col,
      field_type: 'custom_text',
      name: "bulk_spec_cf_#{SecureRandom.hex(4)}",
      label: 'Bulk import spec',
      label_in_portal: 'Bulk import spec',
      position: max_pos + 1,
      visible_in_agent_portal: for_agent_portal,
      editable_in_agent_portal: for_agent_portal)
  end

  # Ensures at least min_count departments exist for the account.
  def ensure_bulk_departments!(account_id, min_count:)
    account = ::Account.find(account_id)
    account.make_current
    ensure_department_form!(account)
    ws = Workspace.primary_workspace.make_current

    have = account.departments.count
    (min_count - have).times do
      name = "BulkImportSpec #{SecureRandom.hex(6)}"
      account.departments.create!(name: name, description: 'bulk import spec', workspace_id: ws.display_id)
    end
  end

  def find_user_from_result(result)
    ::User.find_by(id: result[:id]) rescue nil
  end

  # fixing Msp/AccountModeCheck following msp design pattern guidelines
  def contact_additional_permit_keys
    ::WorkspaceStrategies::Helpers::Contact.fetch(:additional_permit_keys)
  end

  def contact_payload_needs_workspace_ids?
    contact_additional_permit_keys.include?(:belongs_to_workspace_ids)
  end

  def agent_admin_notification_file_name
    ::WorkspaceStrategies::Helpers::Agent.fetch(:admin_notification_file_name)
  end

  def parsed_result_errors(result)
    result[:errors].first[:errors].first rescue {}
  end

  def parsed_result_error_field(result)
    result[:errors].first[:errors].first['field'] rescue ''
  end

  def parsed_result_error_code(result)
    result[:errors].first[:errors].first['code'] rescue ''
  end

  def parsed_result_error_message(result)
    result[:errors].first[:errors].first['message'] rescue ''
  end

  private

  def eligible_bulk_custom_contact_field(account, for_agent_portal)
    cf = account.contact_form&.custom_contact_fields&.first
    cf = nil if cf.present? && for_agent_portal && !cf.editable_in_agent_portal?
    cf
  end

  def next_free_bulk_import_cf_str_column(account)
    used_cols = account.contact_form.contact_fields.pluck(:column_name).compact
    db_key = ::ContactField::CUSTOM_FIELD_PROPS.fetch(:custom_dropdown).fetch(:db_column_type)
    column_limit = ::ContactField::DB_COLUMNS.fetch(db_key)[:column_limits]
    (1..column_limit).map { |i| format('cf_str%02d', i) }.find { |c| used_cols.exclude?(c) }
  end

  def ensure_department_form!(account)
    return if account.department_forms.exists?

    field_params = [
      { label: 'Department Name', type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: 'name', required: true },
      { label: 'Description', type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], default: true, name: 'description' },
      { label: 'Domains for this Department', type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: 'domain_names' },
      { label: 'Department Head', type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: 'head_name' },
      { label: 'Prime User', type: DepartmentFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], default: true, name: 'prime_user_name' }
    ]
    field_params.each { |fp| fp[:id] = SecureRandom.hex(18) }
    form = account.department_forms.build(name: 'Default Department Form', fields: field_params)
    form.save!
    account.clear_department_form_from_cache
  end
end
