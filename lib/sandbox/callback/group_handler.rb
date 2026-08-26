# frozen_string_literal: true
class Sandbox::Callback::GroupHandler

  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @group_data = get_callback_hash(data, "Group")
    @ag_data = data["AgentGroup"]
    send("execute_pre_#{@operation}") if @operation
    load_agent_group if @ag_data.present?
  end

  def perform_post_sync_callbacks
    send("execute_post_#{@operation}") if @operation
    handle_agent_group_changes if @ag_data.present?
  end

  def perform_post_transaction_callbacks
    group = current_account.groups.find_by(id: @import_mapper_info&.dig(GROUP_MODEL.to_sym, @id).presence || @id)
    return unless group
    if @operation == OPERATION_ADDED
      model_changes = @added_group.instance_variable_get(:@model_changes)
    elsif @operation == OPERATION_MODIFIED
      group.reload
      model_changes = @modified_group.instance_variable_get(:@model_changes)
    end
    group.instance_variable_set(:@model_changes, model_changes)
    group.trigger_sb_central_changes
  end

  private

  def current_account
    Account.current
  end

  def get_group
    if @operation.eql?(OPERATION_MODIFIED)
      group = Group.where(id: @id).first
      @group_data.each {|column, value| group.send(:write_attribute, column, value[1]) }
    else
      group = Group.new
      @group_data.each {|column, value| group.send(:write_attribute, column, value) }
    end
    group.instance_variable_set(:@model_changes, group.changes)
    group
  end

  def execute_pre_added
  end

  def execute_post_added
    @added_group = get_group
    @added_group.send(:write_attribute, :id, @import_mapper_info[:Group][@id])
    @added_group.instance_variable_set(:@_start_transaction_state, {new_record: @added_group})
    @added_group.trigger_sb_post_create_callbacks
  end

  def execute_pre_modified
    @modified_group = get_group
  end

  def execute_post_modified
    @modified_group.trigger_sb_post_modify_callbacks if @modified_group
  end

  def execute_pre_deleted
    @deleted_group = get_group
    @deleted_group.instance_variable_set(:@destroyed, true)
    @deleted_group.trigger_sb_pre_delete_callbacks
  end

  def execute_post_deleted
    @deleted_group.trigger_sb_post_delete_callbacks if @deleted_group
  end

  # AgentGroup related callbacks come here
  def get_agent_group(operation, id, data)
    if operation.eql?(OPERATION_ADDED)
      agent_group = current_account.agent_groups.new
      data.each {|column, value| agent_group.send(:write_attribute, column, value) }
      agent_group.instance_variable_set(:@model_changes, agent_group.changes)
      agent_group.safe_send(:write_attribute, :id, @import_mapper_info[AGENT_GROUP_MODEL.to_sym][id])
      agent_group.instance_variable_set(:@_start_transaction_state, {new_record: agent_group})
    else
      agent_group = @ag_list.detect{|ag| ag.id = id}
      if operation.eql?(OPERATION_MODIFIED)
        data.each { |column, value| agent_group.send(:write_attribute, column, value[1]) }
        agent_group.instance_variable_set(:@model_changes, agent_group.changes)
      else
        agent_group.instance_variable_set(:@destroyed, true)
      end
    end
    agent_group
  end

  def load_agent_group
    @ag_list = current_account.agent_groups.where(id: @ag_data.keys.map(&:to_i)).to_a
  end

  def handle_agent_group_changes
    @ag_data.each do |id, data_list|
      data_list.each do |operation, data|
        agent_group = get_agent_group(operation, id.to_i, data)
        send("execute_post_ag_#{operation}", agent_group)
      end
    end
  end

  def execute_post_ag_added(agent_group)
    agent_group.trigger_sb_post_create_callbacks
  end

  def execute_post_ag_modified(agent_group)
    agent_group.trigger_sb_post_update_callbacks
  end

  def execute_post_ag_deleted(agent_group)
    agent_group.trigger_sb_post_delete_callbacks
  end

end