# frozen_string_literal: true
class Sandbox::Callback::RequesterGroupHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @group_data = get_callback_hash(data, REQ_GROUP_MODEL)
    @rg_data = data[REQ_GROUP_MODEL]
  end

  def perform_post_sync_callbacks
    handle_requester_group_changes if @rg_data.present?
  end

  private

  def current_account
    Account.current
  end

  def get_requester_group(operation, id, data)
    if operation.eql?(OPERATION_ADDED)
      requester_group = current_account.requester_groups.new
      data.each { |column, value| requester_group.safe_send(:write_attribute, column, value) }
      requester_group.safe_send(:write_attribute, :id, @import_mapper_info[REQ_GROUP_MODEL.to_sym][@id])
      requester_group.instance_variable_set(:@model_changes, requester_group.changes)
    elsif operation.eql?(OPERATION_MODIFIED)
      requester_group = current_account.requester_groups.where(id: @id).first
      data.each { |column, value| requester_group.safe_send(:write_attribute, column, value[1]) }
      requester_group.instance_variable_set(:@model_changes, requester_group.changes)
    end
    requester_group
  end

  def handle_requester_group_changes
    @rg_data.each do |id, data_list|
      data_list.each do |operation, data|
        requester_group = get_requester_group(operation, id.to_i, data)
        safe_send("execute_post_rg_#{operation}", requester_group)
      end
    end
  end

  def execute_post_rg_added(requester_group)
    requester_group.trigger_sb_post_callbacks
  end

  def execute_post_rg_modified(requester_group)
    requester_group.trigger_sb_post_callbacks
  end
end
