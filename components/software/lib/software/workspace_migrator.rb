# frozen_string_literal: true
class Software::WorkspaceMigrator
  def initialize(account)
    @sw_form = account.cmdb_application_form
    refresh_fields if @sw_form
  end

  def up
    return unless @sw_form
    return if find_field('workspace_id').present?
    update_position('name', 1)
    update_position('description', 2)
    perf_field_action { @sw_form.create_field(workspace_field_data) }
  end

  def down
    return unless @sw_form
    wsf = find_field('workspace_id')
    return if wsf.blank?
    perf_field_action { @sw_form.delete_field(wsf[:id]) }
  end

  private

  def update_position(fname, pos)
    refresh_fields
    field = find_field(fname)
    return if field.blank? || field[:position] == pos
    perf_field_action { @sw_form.update_field(field[:id], {position: pos}) }
  end

  def find_field(fname)
    @sw_form_fields.detect { |f| f[:name] == fname }
  end

  def workspace_field_data
    {
      name: 'workspace_id',
      default: true,
      deleted: false,
      required: false,
      visible: true,
      label: 'Workspace',
      placeholder: 'Select Workspace',
      type: Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      position: 3,
      choices: [],
      fields: [],
      field_options: {},
      column_name: nil,
      custom: false,
      choices_hash: {},
      hint: nil,
      editable: false
    }
  end

  def perf_field_action
    res = yield
    raise res.errors.messages.to_json if res.errors.messages.present?
    refresh_fields
  end

  def refresh_fields
    @sw_form.fields_initialize(false)
    @sw_form.include_fields
    @sw_form_fields = @sw_form.safe_send(:prepare_fields).map(&:deep_symbolize_keys)
  end
end
