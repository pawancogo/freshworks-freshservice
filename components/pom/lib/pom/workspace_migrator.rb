# frozen_string_literal: true
class Pom::WorkspaceMigrator
  def initialize(account)
    @po_form = account.purchase_order_form
    refresh_fields if @po_form
  end

  def up
    return unless @po_form
    return unless find_field('workspace_id').blank?
    perf_field_action { @po_form.create_field(workspace_field_data) }
    update_position('name', 1)
    update_position('po_number', 2)
    update_position('workspace_id', 3)
    save_form
  end

  def down
    return unless @po_form
    wsf = find_field('workspace_id')
    return if wsf.blank?
    perf_field_action { @po_form.delete_field(wsf[:id]) }
    save_form
  end

  private
  def update_position(fname, pos)
    field = find_field(fname)
    return if field.blank? || field[:position] == pos
    perf_field_action { @po_form.update_field(field[:id], {position: pos}) }
  end

  def find_field(fname)
    @po_form_fields.detect { |f| f[:name] == fname }
  end

  def save_form
    @po_form.safe_send(:save_to_service)
    @po_form.update_columns(form_data: @po_form.form_data) if @po_form.changed?
    @po_form.reload
    refresh_fields
  end

  def workspace_field_data
    {
      name: 'workspace_id',
      default: true,
      deleted: false,
      required: true,
      visible: true,
      label: 'Workspace',
      placeholder: 'Select Workspace',
      type: Pom::PurchaseOrderFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      choices: [],
      fields: [],
      field_options: {},
      column_name: nil,
      custom: false,
      choices_hash: {},
      hint: nil,
      editable: true
    }
  end

  def perf_field_action
    res = yield
    raise res.errors.messages.to_json if res.errors.messages.present?
    refresh_fields
  end

  def refresh_fields
    @po_form.fields_initialize(false)
    @po_form.include_fields
    @po_form_fields = @po_form.safe_send(:prepare_fields).map(&:deep_symbolize_keys)
  end
end