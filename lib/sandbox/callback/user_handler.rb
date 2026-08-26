# frozen_string_literal: true
class Sandbox::Callback::UserHandler

  include Sandbox::Constants
  include Sandbox::Utils

  def perform_pre_sync_callbacks(data, import_mapper_info)
    @import_mapper_info = import_mapper_info

    @id, @operation, @user_data = get_callback_hash(data, "User")
    @agent_id, @agent_operation, @agent_data = get_callback_hash(data, "Agent")

    @email_data  = get_callback_array(data, "UserEmail")
    @role_data  = get_callback_array(data, "UserRole")
    @user_role_mapper_data = data['UserRole']
    _f_id, @f_operation, @field_data = get_callback_hash(data, "ContactFieldData")

    send("execute_pre_#{@operation}") if @operation
    send("execute_pre_agent_#{@agent_operation}") if @agent_operation
    send("execute_user_role_handling") if handle_copilot_license?
  end

  def perform_post_sync_callbacks
    # To push contact field to central in the case only the contact field of a user is updated
    push_only_contact_field_to_central if @f_operation.eql?(OPERATION_MODIFIED) && !@operation
    push_deleted_contact_field_data_to_central if @f_operation.eql?(OPERATION_MODIFIED)
    current_account.send("#{@copilot_license_operation}_co_pilot_usage") if @copilot_license_operation
    send("execute_post_#{@operation}") if @operation
    send("execute_post_agent_#{@agent_operation}") if @agent_operation
  end

  def perform_post_transaction_callbacks
    user = current_account.all_users.find_by(id: @import_mapper_info&.dig(USER_MODEL.to_sym, @id).presence || @id)
    return unless user
    if @operation == OPERATION_ADDED
      model_changes = @added_user.instance_variable_get(:@model_changes)
    elsif @operation == OPERATION_MODIFIED
      model_changes = @modified_user.instance_variable_get(:@model_changes)
    end
    user.instance_variable_set(:@model_changes, model_changes)
    user.trigger_sb_central_changes
  end

  private

  def current_account
    Account.current
  end

  def custom_field
    {}.tap{|h| current_account.contact_fields.each{|f| @field_data.key?(f.column_name) && (h[f.name] = @field_data[f.column_name])}}
  end

  def transform_role_data
    @role_data.each do |role|
      role.delete(:id)
      role[:role_id] = @import_mapper_info[:Role][role[:role_id]].present? ? @import_mapper_info[:Role][role[:role_id]] : role[:role_id]
    end
  end

  def get_agent
    agent = current_account.agents.new
    @agent_data.each {|column, value| agent.send(:write_attribute, column, value) }
    user = @id.present? ? get_user : agent.user
    user.send(:write_attribute, :id, @import_mapper_info[:User][@id]) if @import_mapper_info[:User][@id].present?
    transform_role_data if @operation == OPERATION_ADDED && @role_data.present?
    user.user_roles_attributes = @role_data
    agent.user = user
    agent
  end

  def get_user
    if @operation.eql?(OPERATION_MODIFIED)
      user = current_account.all_users.find_by(id: @id)
      @user_data.each { |column, value| user.send(:write_attribute, column, value[1]) }
    else
      user = current_account.users.new
      @user_data.each { |column, value| user.send(:write_attribute, column, value) }
    end
    user.instance_variable_set(:@model_changes, user.changes)
    if @email_data
      @email_data.each { |h| h.delete(:id) }
      user.primary_email = current_account.user_emails.new(@email_data.detect{|e| e[:primary_role]}) if @operation.eql?(OPERATION_ADDED)
      user.user_emails_attributes = @email_data
    end
    user.custom_field = custom_field if @field_data
    user
  end

  def execute_pre_added
    @added_user = get_user
    @added_user.handle_sb_pre_create
  end

  def execute_post_added
    @added_user.send(:write_attribute, :id, @import_mapper_info[:User][@id])
    @added_user.instance_variable_set(:@_start_transaction_state, { new_record: @added_user })
    @added_user.trigger_sb_post_create if @added_user
  end

  def execute_pre_modified
    @modified_user = get_user
    @modified_user.handle_sb_pre_modify if @modified_user
  end

  def execute_post_modified
    @modified_user.trigger_sb_post_modify if @modified_user
  end

  def execute_pre_deleted
    @deleted_user = get_user
  end

  def execute_post_deleted
    @deleted_user.trigger_sb_post_delete if @deleted_user
  end

  # Agent callbacks come here
  def execute_pre_agent_added
  end

  def execute_post_agent_added
    agent = get_agent
    agent.send(:write_attribute, :id, @import_mapper_info[:Agent][@agent_id])
    agent.instance_variable_set(:@_start_transaction_state, {new_record: agent})
    agent.trigger_sb_post_create_callbacks
  end

  def execute_pre_agent_modified

  end

  def execute_post_agent_modified
  end

  def execute_pre_agent_deleted
    @deleted_agent = get_agent
    @deleted_agent.instance_variable_set(:@destroyed, true)
    @deleted_agent.trigger_sb_pre_delete_callbacks
  end

  def execute_post_agent_deleted
    @deleted_agent.trigger_sb_post_delete_callbacks
  end

  def get_modified_user_from_parent
    @modified_user ||= current_account.all_users.where(id: @parent_id).first
  end

  def push_only_contact_field_to_central
    return unless get_modified_user_from_parent
    @modified_user.instance_variable_set(:@model_changes, { custom_fields: @field_data })
    @modified_user.trigger_sb_central_changes
  end

  def push_deleted_contact_field_data_to_central
    return unless get_modified_user_from_parent
    deleted_fields = @import_mapper_info.dig(:sync_deleted_fields, :ContactField)
    @modified_user.push_deleted_contact_field_to_central(deleted_fields) if deleted_fields.present?
  end

  def handle_copilot_license?
    current_account.freddy_addons_enabled? && @user_role_mapper_data.present?
  end

  def execute_user_role_handling
    added_copilot_roles = []
    deleted_copilot_roles = []
    @user_role_mapper_data.each do |_user_role_id, user_role_action_data|
      user_role_action_data.each do |action, user_role_data|
        @user_id = user_role_data[:user_id]
        prod_account = current_account
        begin
          Sharding.select_sandbox_shard do
            account = Account.fetch_by_id(prod_account.sandbox_account_id).make_current
            role = account.roles.find_by(id: user_role_data[:role_id])
            if role && role.co_pilot_abilities?
              added_copilot_roles << user_role_data[:role_id] if action == OPERATION_ADDED
              deleted_copilot_roles << user_role_data[:role_id] if action == OPERATION_DELETED
            end
          end
        ensure
          Account.reset_current_account
          prod_account.make_current
        end
      end
    end
    set_copilot_license_operation(added_copilot_roles, deleted_copilot_roles)
  end

  def set_copilot_license_operation(added_copilot_roles, deleted_copilot_roles)
    modified_user = current_account.all_users.find_by(id: @user_id)
    existing_copilot_roles = (@operation != OPERATION_ADDED && modified_user) ? modified_user.user_roles.includes(:role).exclude_archived_ws.select { |user_role| user_role.role.co_pilot_abilities? }.map(&:role_id) : []
    has_copilot_abilities = existing_copilot_roles.present?
    final_copilot_roles = (existing_copilot_roles + added_copilot_roles - deleted_copilot_roles).present?
    if has_copilot_abilities && !final_copilot_roles
      @copilot_license_operation = :decr
    elsif !has_copilot_abilities && final_copilot_roles
      @copilot_license_operation = :incr
    end
  end
end
