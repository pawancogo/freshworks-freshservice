# frozen_string_literal: true
class Sandbox::Callback::TagHandler
  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    @id, @operation, @data = get_callback_hash(data, HELPDESK_TAG_MODEL)
    @tag_data = data[HELPDESK_TAG_MODEL]
  end

  def perform_post_sync_callbacks
    handle_tag_changes if @tag_data.present?
  end

  def perform_post_transaction_callbacks
    @tag_data.each do |_id, data_list|
      data_list.each do |operation, data|
        tag_with_model_changes = get_tag(operation, data)
        tag = Account.current.tags.find_by(id: @import_mapper_info&.dig(HELPDESK_TAG_MODEL.to_sym, @id).presence || @id)
        tag.instance_variable_set(:@model_changes, tag_with_model_changes.changes)
        tag.trigger_sb_central_changes
      end
    end
  end

  private

  def get_tag(operation, data)
    if operation.eql?(OPERATION_MODIFIED)
      helpdesk_tag = Account.current.tags.find_by(id: @id)
      data.each { |column, value| helpdesk_tag.safe_send(:write_attribute, column, value[1]) }
    elsif operation.eql?(OPERATION_ADDED)
      helpdesk_tag = Account.current.tags.new
      data.each { |column, value| helpdesk_tag.safe_send(:write_attribute, column, value) }
      helpdesk_tag.safe_send(:write_attribute, :id, @import_mapper_info[HELPDESK_TAG_MODEL.to_sym][@id])
    end
    helpdesk_tag.instance_variable_set(:@model_changes, helpdesk_tag.changes)
    helpdesk_tag
  end

  def handle_tag_changes
    @tag_data.each do |_id, data_list|
      data_list.each do |operation, data|
        tag_list = get_tag(operation, data)
        safe_send("execute_post_#{operation}", tag_list)
      end
    end
  end

  def execute_post_added(tag_list)
    tag_list.trigger_sb_post_create_callbacks
  end

  def execute_post_modified(tag_list)
    tag_list.trigger_sb_post_update_callbacks
  end
end
