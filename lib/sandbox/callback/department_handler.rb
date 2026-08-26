# frozen_string_literal: true
class Sandbox::Callback::DepartmentHandler
  include Sandbox::Constants
  include Sandbox::ModelConstants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @department_data = get_callback_hash(data, ITIL_DEPARTMENT_MODEL)
    _f_id, @f_operation, @field_data = get_callback_hash(data, DEPARTMENT_FORM_FIELD_DATA_MODEL)
    send("execute_pre_#{@operation}") if @operation
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
  end

  def perform_post_transaction_callbacks
    department = current_account.departments.find_by(id: @import_mapper_info&.dig(ITIL_DEPARTMENT_MODEL.to_sym, @id).presence || @id)
    return unless department
    if @operation == OPERATION_ADDED
      model_changes = @added_department.instance_variable_get(:@model_changes)
    elsif @operation == OPERATION_MODIFIED
      department.reload
      model_changes = @modified_department.instance_variable_get(:@model_changes)
    end
    department.instance_variable_set(:@model_changes, model_changes)
    department.trigger_sb_central_changes
  end

  private

  def current_account
    Account.current
  end

  def get_department
    if @operation.eql?(OPERATION_ADDED)
      department = current_account.departments.new
      @department_data.each { |column, value| department.send(:write_attribute, column, value) }
    else
      department = current_account.departments.find_by(id: @id)
      @department_data.each { |column, value| department.send(:write_attribute, column, value[1]) }
    end
    if @field_data
      if @f_operation.eql?(OPERATION_ADDED)
        @field_data.each { |column, value| department.flexifield.send(:write_attribute, column, value) }
      else
        @field_data.each { |column, value| department.flexifield.send(:write_attribute, column, value[1]) }
      end
    end
    department.instance_variable_set(:@model_changes, department.changes)
    department
  end

  def execute_pre_added
    @added_department = get_department
    @added_department.trigger_sb_pre_create
  end

  def execute_post_added
    @added_department.send(:write_attribute, :id, @import_mapper_info[ITIL_DEPARTMENT_MODEL.to_sym][@id])
    @added_department.instance_variable_set(:@_start_transaction_state, { new_record: @added_department })
    @added_department.trigger_sb_post_create
  end

  def execute_pre_modified
    @modified_department = get_department
    @modified_department.trigger_sb_pre_modify
  end

  def execute_post_modified
    @modified_department.trigger_sb_post_modify
  end

  def execute_pre_deleted
    @deleted_department = get_department
    @deleted_department.trigger_pre_deletion_callbacks
  end

  def execute_post_deleted
    @deleted_department.trigger_sb_post_delete
  end
end
