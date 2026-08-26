# frozen_string_literal: true
module InstanceManagementConcerns
  module SandboxConcern
  extend ActiveSupport::Concern
  include Sandbox::SandboxMapperUtil
  include Sandbox::ReverseSync::Constants

  included do
    cattr_accessor :parent_module, :parent_column, :diff_allowed
    after_commit :sync_global_ws_data if respond_to?(:after_commit)
  end

  module ClassMethods
    def handle_sandbox_operation(options = {})
      before_save :persist_dirty_data, if: -> { diff_allowed } # This needs to be removed in future
      after_save :sbc_mark_dirty_data, if: -> { diff_allowed && sb_exist? }
      after_destroy :sbc_mark_dirty_data, if: -> { diff_allowed && sb_exist? }
      self.parent_module = options.delete(:parent_module)
      self.parent_column = options.delete(:parent_column)
      self.diff_allowed = options.delete(:diff_allowed) || true
    end
  end

  def sbc_mark_dirty_data
    retry_count = 0
    begin
      return unless Account.current.is_sandbox? && !Thread.current[:reverse_sync] && !Thread.current[:sandbox_data_migration] && !Thread.current[:destroy_sandbox]
      klass_id = id
      klass_name = self.class.name.underscore
      touched_mod = true
      while klass_name.present?
        klass = klass_name.camelize.constantize
        klass_name = klass_name.camelize if Account.current.sandbox_v3?
        sb_data = fetch_mapper_data(klass_id, klass_name)
        op_type = touched_mod ? operation_type : :modified
        create_sb_data(klass_name, klass_id, op_type, try(:workspace_id)) unless skip_mark_dirty_data(sb_data, klass.name, op_type, touched_mod)
        klass_obj = ((touched_mod && op_type == :deleted) ? self : klass.find(klass_id))
        klass_id = klass_obj.safe_send(klass.parent_column) if klass.parent_column.present?
        klass_name = fetch_klass_name(klass_obj, klass)
        touched_mod = false
      end
    rescue => e
      retry_count += 1
      if retry_count < 3
        Rails.logger.info("sbc_mark_dirty_data_failed model=#{self.class.name}, account_id: #{Account.current.id}, retry_count #{retry_count}")
        retry
      else
        Rails.logger.info("sbc_mark_dirty_data_failed model=#{self.class.name}, id=#{id}, message=#{e.message}, trace=#{e.backtrace}")
        NewRelic::Agent.notice_error(e, {description: "sbc_mark_dirty_data_failed for account id - #{Account.current.id} \n model=#{self.class.name}, id=#{id}, message=#{e.message}, trace=#{e.backtrace}"})
        false
      end
    end
  end

  # def parent_module_name(klass)
  #   return klass.parent_module unless (klass.name.eql?("Helpdesk::PicklistValue") || klass.name.eql?("Itil::PicklistValue"))
  #   p_m_name = pickable.class.name
  #   return nil if p_m_name.eql?("Helpdesk::PicklistValue") || p_m_name.eql?("Itil::PicklistValue")
  #   p_m_name.underscore
  # end

  def sync_global_ws_data
    return unless reverse_syncable?
    args = {
      id: id,
      table_name: self.class.name,
      module_name: self.class.name,
      single_object: true,
      account_id: Account.current.id,
      user_id: User.current.try(:id)
    }
    args[:deleted_record_ids] = [id] if transaction_include_any_action?([:destroy])
    SidekiqWorker.enqueue(Sandbox::ReverseSyncWorker, args)
  end

  def persist_dirty_data
    @sb_prev_changes = self.changes
  end

  private

  def skip_mark_dirty_data(sb_data, class_name, op_type, touched_mod = false)
    if touched_mod && op_type == :modified && sb_data.blank? && class_name.in?(Sandbox::Constants::DIRTY_DATA_PERSISTED_MODULES)
      return false if class_name.in?(Sandbox::Constants::CATEGORY_SHAREABLE_MODELS)
      ignorable_columns = []
      # This needs to be changed
      ignorable_columns += Sandbox::Constants::FILTER_COLUMNS
      ignorable_columns += Sandbox::ModelConstants::MODEL_FILTER_COLUMNS[class_name.to_sym].presence || []
      ignorable_columns += Sandbox::Constants::DIRTY_DATA_IGNORABLE_COLUMNS[class_name.to_s].presence.presence || []
      prev_changes = @sb_prev_changes.except(*ignorable_columns)
      return true if prev_changes.blank?
    end
    return false if sb_data.blank?
    sbd_op_type = sb_data.mapper_key.to_sym
    return true if sbd_op_type == op_type
    if sbd_op_type == :added
      sb_data.destroy if delete_sb_data(op_type, sb_data)
      return true
    end
    sb_data.destroy if op_type == :deleted && sbd_op_type == :modified
    false
  end

  def sb_exist?
    return unless Account.current.try(:v2_prod?)
    return true if Workspace.multi_workspace_mode? && Workspace.current.try(:display_id) == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    create_job.present?
  end

  def create_job
    @_create_job ||= begin
      prop = Account.current.is_sandbox? ? :prod_account_id : :id
      create_jb_args = {
        account_id: Account.current.safe_send(prop),
        job_type: SandboxJob::JOB_TYPES[:account_creation],
        status: SandboxJob::STATUSES[:completed],
        workspace_id: @workspace_id || fetch_ws_id || try(:workspace_id)
      }
      SandboxJob.find_by(create_jb_args)
    end
  end

  def fetch_ws_id
    Rails.logger.info("fetch_ws_id ::: single_workspace_mode ::: #{Workspace.single_workspace_mode} ::: Workspace.current ::: #{Workspace.current.inspect}")
    if Sandbox::Constants::TPCR_FIELD_MODELS.include?(self.class.name) && field_type == 'default_workspace'
      return Workspace.multi_workspace_mode? ? Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    end
    return item.workspace_id if Workspace.multi_workspace_mode? && instance_of?(Catalog::GroupVisibility)
    return workspace_id if instance_of?(Catalog::Item)
    return Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if Workspace.multi_workspace_mode? && (Sandbox::Constants::ROLE_SPECIFIC_MODULES.include?(self.class.name) || instance_of?(Itil::RequesterGroup))
    return workspace_id if !instance_of?(Itil::Cab) && !instance_of?(AgentGroup) && self.class.respond_to?(:column_names) && self.class.column_names.include?('workspace_id') && workspace_id.present? && Workspace.multi_workspace_mode?
    return Workspace::PRIMARY_WORKSPACE_DISPLAY_ID if Workspace.single_workspace_mode && (Workspace.current.blank? || Workspace.current.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    Workspace.current.try(:display_id)
  end

  def create_sb_data(klass_name, klass_id, op_type, workspace_id = nil)
    if Account.current.sandbox_v3?
      workspace_id = Workspace::PRIMARY_WORKSPACE_DISPLAY_ID if Workspace.single_workspace_mode && Sandbox::ModelConstants::GLOBAL_MODELS_WITH_WORKSPACE_ID.include?(self.class.name)
      sandbox_data_args = { module_name: fetch_module_name(klass_name), sb_record_id: klass_id, mapper_key: op_type, workspace_id: workspace_id || fetch_ws_id}
    else
      @workspace_id = workspace_id
      sandbox_data_args = { sb_job_id: create_job.id, module_name: fetch_module_name(klass_name), sb_record_id: klass_id, mapper_key: op_type }
    end
    execute_on_sandbox_mapper(:create, sandbox_data_args)
  end

  def delete_sb_data(operation_type, sb_data)
    operation_type == :deleted || (operation_type == :modified && @sb_prev_changes.present? && @sb_prev_changes.key?('deleted'))
  end

  def destroy_sb_data(sb_data)
   sb_data.destroy
  end

  def operation_type
    @_operation_type ||= begin
      case
      when transaction_include_any_action?([:create]) then :added
      when transaction_include_any_action?([:update]) then :modified
      else :deleted
      end
    end
  end

  def fetch_module_name(klass_name)
    klass = klass_name.camelize.constantize
    klass_name = Sandbox::Constants::MODULES_NAME_MAPPER.key?(klass.name) ? Sandbox::Constants::MODULES_NAME_MAPPER[klass.name] : klass_name
    Account.current.sandbox_v3? ? klass_name.camelize : klass_name
  end

  def fetch_klass_name(klass_obj, klass)
    return nil if klass.name.in?(Sandbox::Constants::OVERRIDE_PARENT_MODULES_LIST)
    klass_obj.safe_send(:parent_module) || klass.parent_module
  end

  def fetch_mapper_data(klass_id, klass_name, workspace_id = nil)
    if Account.current.sandbox_v3?
      workspace_id ||= fetch_ws_id
      mapper_args = { workspace_id: workspace_id, module_name: fetch_module_name(klass_name), sb_record_id: klass_id, account_id: Account.current.prod_account_id, mapper_key: Sandbox::Constants::MAPPER_OPERATION }
    else
      @workspace_id = workspace_id
      mapper_args = { sb_job_id: create_job.id, module_name: fetch_module_name(klass_name), sb_record_id: klass_id, account_id: Account.current.prod_account_id, mapper_key: Sandbox::Constants::MAPPER_OPERATION }
    end
    execute_on_sandbox_mapper(:find, mapper_args)
  end

  def global_config?
    GLOBAL_ONLY_MODULES.include?(self.class.name) || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID == workspace_id
  end

  def reverse_syncable?
    Account.current.sandbox_v3? && Account.current.has_sandbox? && Workspace.multi_workspace_mode? &&
    REVERSE_SYNCABLE_MODULES.include?(self.class.name) && (global_config? || is_a?(WorkspacePrivilege))
  end
  end
end
