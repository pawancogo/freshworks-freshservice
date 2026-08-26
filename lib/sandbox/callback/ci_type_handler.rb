class Sandbox::Callback::CiTypeHandler
  include Sandbox::Constants
  include Sandbox::Utils
  include Sandbox::Handler::ImportHandler

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @ci_type_data = get_callback_hash(data, 'Cmdb::CiType')
    @fields = data['Cmdb::CiTypeField']
    @nested_fields = data['Cmdb::NestedField']
    safe_send("execute_pre_#{@operation}") if @operation
  end

  def perform_post_sync_callbacks
    @ci_type_id_mapper = @import_mapper_info[:"Cmdb::CiType"].invert
    safe_send("execute_post_#{@operation}") if @operation
    execute_type_field_callback if @fields.present?
    execute_nested_field_callback if @nested_fields.present?
  end

  def perform_post_transaction_callbacks
    ci_type = Account.current.ci_types.find_by(id: @import_mapper_info&.dig(CMDB_CI_TYPE_MODEL.to_sym, @id).presence || @id)
    return unless ci_type
    if @operation == OPERATION_ADDED
      model_changes = @added_ci_type.instance_variable_get(:@model_changes)
    elsif @operation == OPERATION_MODIFIED
      ci_type.reload
      model_changes = @modified_ci_type.instance_variable_get(:@model_changes)
    end
    ci_type.instance_variable_set(:@model_changes, model_changes)
    ci_type.trigger_sb_central_changes
  end

  private

  def get_ci_type
    if @operation.eql?(OPERATION_MODIFIED)
      ci_type = Account.current.ci_types.find_by(id: @id)
      @ci_type_data.each { |column, value| ci_type.safe_send(:write_attribute, column, value[1]) }
    else
      ci_type = Account.current.ci_types.new
      @ci_type_data.each { |column, value| ci_type.safe_send(:write_attribute, column, value) }
    end
    ci_type.instance_variable_set(:@model_changes, ci_type.changes)
    ci_type
  end

  def get_ci_type_field(field_id, field_operation, field_data)
    if field_operation.eql?(OPERATION_MODIFIED)
      ci_type_field = Account.current.ci_type_fields.find_by(id: field_id)
      field_data.each do |column, value|
        value = (column == :field_options) ? {}.tap { |hsh| value[1].each { |val| hsh.merge!(val) } } : value[1]
        ci_type_field.safe_send(:write_attribute, column, value)
      end
    else
      ci_type_field = Account.current.ci_type_fields.new
      field_data.each { |column, value| ci_type_field.safe_send(:write_attribute, column, value) }
    end
    ci_type_field.instance_variable_set(:@model_changes, ci_type_field.changes)
    ci_type_field
  end

  def get_nested_field(nest_id, nest_operation, nest_data)
    if nest_operation.eql?(OPERATION_MODIFIED)
      nested_field = Account.current.nested_fields.find_by(id: nest_id)
      nest_data.each { |column, value| nested_field.safe_send(:write_attribute, column, value[1]) }
    else
      nested_field = Account.current.nested_fields.new
      nest_data.each { |column, value| nested_field.safe_send(:write_attribute, column, value) }
    end
    nested_field.instance_variable_set(:@model_changes, nested_field.changes)
    nested_field
  end

  def execute_pre_added
    @added_ci_type = get_ci_type
  end

  def execute_post_added
    @added_ci_type.safe_send(:write_attribute, :id, @import_mapper_info[:'Cmdb::CiType'][@id])
    @added_ci_type&.instance_variable_set(:@_start_transaction_state, { new_record: true })
    @added_ci_type.trigger_sb_post_create_callbacks
  end

  def execute_pre_modified
    @modified_ci_type = get_ci_type
    @modified_ci_type&.trigger_sb_pre_update_callbacks
  end

  def execute_post_modified
    @modified_ci_type&.trigger_sb_post_update_callbacks
  end

  def execute_type_field_callback
    @fields.each do |field_id, field_data|
      ci_type_field = get_ci_type_field(field_id.to_i, field_data.first[0], field_data.first[1])
      ci_type_field.safe_send(:write_attribute, :id, @import_mapper_info[:'Cmdb::CiTypeField'][field_id.to_i]) unless ci_type_field.id
      ci_type_field&.instance_variable_set(:@_start_transaction_state, { new_record: true }) if field_data.first[0].eql?(OPERATION_ADDED)
      sb_ci_type_id = @ci_type_id_mapper[ci_type_field.ci_type_id].presence || ci_type_field.ci_type_id
      mapper_id = "#{sb_ci_type_id}/#{field_data.first[1][:column_name]}"

      if Account.current.sandbox_assets? && ci_type_field.new_record?
        ci_type_field.check_field_limit
        update_record(ci_type_field.class.name, ci_type_field.id, { column_name: ci_type_field.column_name }) unless ci_type_field.column_name.eql?(field_data.first[1][:column_name])
        @field_ff_transform_mapper[ci_type_field.table_name.to_sym][mapper_id] ||= {}
        @field_ff_transform_mapper[ci_type_field.table_name.to_sym][mapper_id] = "#{ci_type_field.ci_type_id}/#{ci_type_field.column_name}"
      end
      ci_type_field.trigger_sb_post_callback
    end
  end

  def execute_nested_field_callback
    @nested_fields.each do |nest_id, nest_data|
      nested_field = get_nested_field(nest_id.to_i, nest_data.first[0], nest_data.first[1])
      nested_field.safe_send(:write_attribute, :id, @import_mapper_info[:'Cmdb::NestedField'][nest_id.to_i]) unless nested_field.id
      nested_field&.instance_variable_set(:@_start_transaction_state, { new_record: true }) if nest_data.first[0].eql?(OPERATION_ADDED)
      sb_ci_type_id = @ci_type_id_mapper[nested_field.ci_type_id].presence || nested_field.ci_type_id
      mapper_id = "#{sb_ci_type_id}/#{nest_data.first[1][:column_name]}"

      if Account.current.sandbox_assets? && nested_field.new_record?
        nested_field.check_field_limit
        update_record(nested_field.class.name, nested_field.id, { column_name: nested_field.column_name }) unless nested_field.column_name.eql?(nest_data.first[1][:column_name])
        @field_ff_transform_mapper[nested_field.table_name][mapper_id] ||= {}
        @field_ff_transform_mapper[nested_field.table_name][mapper_id] = "#{nested_field.ci_type_id}/#{nested_field.column_name}"
      end
      nested_field.trigger_sb_post_callback
    end
  end
end
