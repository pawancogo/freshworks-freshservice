class Sandbox::Callback::ContactFieldHandler
  include Sandbox::Constants
  include Sandbox::Utils
  include Cache::Memcache::ContactField

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @contact_field_data = get_callback_hash(data, 'ContactField')
    @import_mapper_info[:sync_deleted_fields][:ContactField] ||= []
    # custom_field is being persisted here since during perform_pre_sync_callbacks the field_type is
    # a string(:custom_number) but by perform_post_sync_callbacks it will be converted to a number because of transform_field_type
    @custom_contact_field = custom_field?
    send("execute_pre_#{@operation}") if @operation
  end

  def perform_post_sync_callbacks
    Account.current.association(:contact_form).reload if Account.current.contact_form.nil?
    send("execute_post_#{@operation}") if @operation
    clear_contact_fields_cache
  end

  def perform_post_transaction_callbacks
    contact_field = Account.current.contact_fields.find_by(id: @import_mapper_info&.dig(CONTACT_FIELD_MODEL.to_sym, @id).presence || @id)
    return unless contact_field
    if @operation == OPERATION_ADDED
      model_changes = @added_contact_field.instance_variable_get(:@model_changes)
    elsif @operation == OPERATION_MODIFIED
      contact_field.reload
      model_changes = @modified_custom_field.instance_variable_get(:@model_changes)
    end
    contact_field.instance_variable_set(:@model_changes, model_changes)
    contact_field.trigger_sb_central_changes
  end

  private

  def get_contact_field
    if @operation.eql?(OPERATION_ADDED)
      contact_field = Account.current.contact_fields.new
      @contact_field_data.each { |column, value| contact_field.safe_send(:write_attribute, column, value) }
      if @contact_field_data[:field_type].is_a?(Numeric)
        contact_field.field_type = ContactField::CUSTOM_FIELD_TYPE_TOKEN_BY_KEYS[@contact_field_data[:field_type]]
      else
        contact_field.field_type = @contact_field_data[:field_type]
      end
    else
      contact_field = Account.current.contact_fields.find_by(id: @id)
      @contact_field_data.each { |column, value| contact_field.safe_send(:write_attribute, column, value[1]) } if @operation.eql?(OPERATION_MODIFIED)
      contact_field&.instance_variable_set(:@model_changes, contact_field&.changes)
    end
    contact_field
  end

  def execute_pre_added
    return unless @custom_contact_field
    @added_contact_field = get_contact_field
  end

  def execute_post_added
    return unless @custom_contact_field
    @added_contact_field&.safe_send(:write_attribute, :id, @import_mapper_info[:'ContactField'][@id])
    @added_contact_field&.instance_variable_set(:@_start_transaction_state, { new_record: @added_contact_field })
    @added_contact_field&.trigger_sb_post_create_callbacks
  end

  def execute_pre_modified
    @modified_custom_field = get_contact_field
  end

  def execute_post_modified
    @modified_custom_field&.trigger_sb_post_update_callbacks
  end

  def execute_pre_deleted
    @deleted_custom_field = get_contact_field
    @deleted_custom_field&.instance_variable_set(:@destroyed, true)

  end

  def execute_post_deleted
    @deleted_custom_field&.trigger_sb_post_delete_callbacks
    @import_mapper_info[:sync_deleted_fields][:ContactField] << custom_field_params(@deleted_custom_field)
  end

  def custom_field_params(custom_field)
    {
      'name' => custom_field.name,
      'column' => custom_field.column_name,
      'label' => custom_field.label,
      'value' => nil,
      'type' => custom_field.field_type.to_s.sub('custom_', '')
    }
  end

  def custom_field?
    field_type = @contact_field_data&.dig(:field_type)
    return false unless field_type
    ContactField::CUSTOM_FIELDS_SUPPORTED.include?(field_type.to_sym)
  end
end
