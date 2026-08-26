# frozen_string_literal: true
module InstanceManagement
  class ConfigSet < ApplicationRecord
    include InstanceManagement::InternalInstanceConfig::Constants
    include SanitizeSetter

    self.table_name = :config_sets
    self.primary_key = :id

    attr_accessor :path, :from_ui, :microservice_status_update

    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :config_sets
    belongs_to :target_workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :config_sets
    belongs_to :target_account, class_name: 'Account', primary_key: :id, inverse_of: :config_sets
    belongs_to :source_account, class_name: 'Account', primary_key: :id, inverse_of: :config_sets
    belongs_to :target_cloned_instance, class_name: 'InstanceManagement::ClonedInstance', primary_key: :id, foreign_key: :target_instance_id, inverse_of: false
    belongs_to :source_cloned_instance, class_name: 'InstanceManagement::ClonedInstance', primary_key: :id, foreign_key: :source_instance_id, inverse_of: :config_sets

    has_many :all_config_set_items, class_name: 'InstanceManagement::ConfigSetItem'
    has_many :config_set_items, -> { where(dependency: 0) }, class_name: 'InstanceManagement::ConfigSetItem', inverse_of: :config_set
    has_many :dependent_config_set_items, -> { unscope(where: :dependency).where('dependency > 0') }, class_name: 'InstanceManagement::ConfigSetItem'

    enum status: { not_initiated: 0, initiated: 1, in_progress: 2, completed: 3, failed: 4, partially_failed: 5, permission_failed: 6, trashed: 7, import_initiated: 9 }
    enum operation_type: { export_set: 1, import_set: 2, configuration_set: 3 }
    enum dependency_status: { dependency_initiated: 1, dependency_completed: 2, dependency_failed: 3 }
    enum action_status: { action_status_initiated: 1, action_status_completed: 2, action_status_failed: 3 }
    enum operation_context: { selective_sync: 0, clone_account: 1, workspace_migration: 2 }

    sanitize_setter :name, :description

    validates :name, presence: true

    before_validation :set_default_values
    validate :validate_cloned_instance

    before_create :validate_name_uniqueness, :validate_target_account_acl
    after_update_commit :initiate_cleanup, if: -> { status_previously_changed? && trashed? }
    after_update_commit :trigger_clone_if_required, if: -> { microservice_status_update.present? }
    after_commit :update_sync_data, on: :update, if: :selective_sync_done?

    scope :order_by_module_order, -> (module_types) {
      sanitized_module_types = module_types.map { |module_type| ActiveRecord::Base.connection.quote(module_type) }.join(', ')
      order(Arel.sql("field(module_type, #{sanitized_module_types})"))
    }

    scope :import_sets, -> { where(operation_type: InstanceManagement::ConfigSet.operation_types[:import_set]) }
    scope :active, -> { where.not(status: :trashed) }

    alias_attribute :source_workspace_id, :workspace_id
    alias_method :source_workspace, :workspace

    BULK_BATCH_SIZE = 200
    CONFIG_SET_ITEM_BULK_SAVE_BATCH = 250

    CONFIG_SET_WORKER_MAP = {
      calculate_action_status: {
        selective_sync: InstanceManagement::CalculateActionStatus,
        workspace_migration: InstanceManagement::CalculateWsActionStatus
      },
      calculate_dependencies: {
        selective_sync: InstanceManagement::CalculateMissingDependencies,
        workspace_migration: InstanceManagement::CalculateWsMissingDependencies
      },
      selective_sync: {
        selective_sync: InstanceManagement::SelectiveSyncWorker,
        workspace_migration: InstanceManagement::WorkspaceConfigMigrationWorker
      }
    }

    store :additional_data, accessors: [:dependency, :action_status]

    InstanceManagement::ConfigSet.dependency_statuses.each do |status, _value|
      define_method("#{status}?") do
        dependency&.dig(:status) == InstanceManagement::ConfigSet.dependency_statuses[status]
      end
    end

    InstanceManagement::ConfigSet.action_statuses.each do |status, _value|
      define_method("#{status}?") do
        action_status&.dig(:status) == InstanceManagement::ConfigSet.action_statuses[status]
      end
    end

    def action_status=(new_action_status)
      new_status = InstanceManagement::ConfigSet.action_statuses[new_action_status[:status]]
      new_action_status[:status] = new_status if new_status
      super(new_action_status)
      save!
    end

    def dependency=(new_dependency)
      new_status = InstanceManagement::ConfigSet.dependency_statuses[new_dependency[:status]]
      new_dependency[:status] = new_status if new_status
      super(new_dependency)
      save!
    end

    def set_default_values
      self.operation_type ||= InstanceManagement::ConfigSet.operation_types[:export_set]
      self.status ||= InstanceManagement::ConfigSet.statuses[:not_initiated]
      self.operation_context ||= InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      self.created_by ||= User.current.try(:id)
      self.updated_by = User.current.try(:id)
      initialize_defaults
    end

    def path
      "config_set_data/#{source_account_id}/config_set/#{linked_config_set_id}"
    end

    def export_path
      "config_set_data/#{source_account_id}/config_set/#{id}"
    end

    def linked_config_set
      Account.current.config_sets.find_by(linked_config_set_id: id, operating_account_id: account_id)
    end

    def bulk_save_items(config_set_items)
      config_set_items.each_slice(CONFIG_SET_ITEM_BULK_SAVE_BATCH) do |config_set_item_batch|
        InstanceManagement::ConfigSetItem.import(config_set_item_batch, on_duplicate_key_ignore: true)
      end
    end

    def target_account_name
      target_cloned_instance.name
    end

    def fetch_worker_class(action)
      CONFIG_SET_WORKER_MAP[action][operation_context.to_sym]
    end

    def trigger_clone_if_required
      status_met = MicroserviceFlowService.all_services_met_status?(self, microservice_status_update)
      return unless status_met

      case microservice_status_update
      when STATUS[:CONFIGURATION_SYNCED]
        GlobalSidekiqWorker.enqueue(InstanceManagement::ExportDataWorker, {
          account_id: source_account_id,
          config_set_id: id,
          acts_as_tenant: true
        })
      when STATUS[:DATA_EXPORT_PROCESSED]
        if configuration_set?
          SidekiqWorker.enqueue(InstanceManagement::DependencyCalculatorWorker, {
                                account_id: account_id,
                                acts_as_tenant: true,
                                action: :populate
          })
        else
          self.microservice_status_update = nil
          MicroserviceFlowService.trigger_import(self)
        end
      end
    end

    private

    def initiate_cleanup
      SidekiqWorker.enqueue(InstanceManagement::ConfigSetDestroyWorker, { account_id: Account.current.id, config_set_id: id })
    end

    def initialize_defaults
      if export_set?
        initialize_export_set
      elsif import_set?
        initialize_import_set
      end
      self.workspace_id ||= Workspace.current.display_id
    end

    def initialize_export_set
      self.source_account_id ||= Account.current.id
      self.target_account_id ||= target_cloned_instance.cloned_account_id
      self.source_instance_id ||= Account.current.current_instance.id
    end

    def initialize_import_set
      self.target_account_id ||= Account.current.id
      self.source_account_id ||= source_cloned_instance.cloned_account_id
      self.target_instance_id ||= Account.current.current_instance.id
    end

    def validate_cloned_instance
      return unless new_record? && !configuration_set?
      if export_set? && from_ui
        errors.add(:source_instance_id, I18n.t('activerecord.errors.models.instance_management/config_set.sandbox_not_ready')) unless source_cloned_instance&.completed? && target_cloned_instance&.completed?
      elsif export_set?
        errors.add(:target_instance_id, I18n.t('activerecord.errors.models.instance_management/config_set.invalid_target_account')) unless target_cloned_instance.additional_data&.dig('cross_pod') || (target_cloned_instance.present? && (target_cloned_instance.created? || target_cloned_instance.completed_or_account_created?))
      else
        errors.add(:source_instance_id, I18n.t('activerecord.errors.models.instance_management/config_set.invalid_source_account')) unless target_cloned_instance.additional_data&.dig('cross_pod') || (source_cloned_instance.present? && (source_cloned_instance.created? || source_cloned_instance.configuration_in_progress? || source_cloned_instance.completed_or_account_created?))
      end
    end

    def destroy_dependents
      dependent_config_set_items.in_batches.delete_all
    end

    def update_sync_data
      Account.current.current_instance.update(last_sync_by: User.current.api_name, last_sync_at: Time.now.utc)
    end

    def selective_sync_done?
      import_set? && selective_sync? && status_previously_changed? && (completed? || failed? || partially_failed? || permission_failed?)
    end

    def validate_name_uniqueness
      config_set_exist = Account.current.config_sets.find_by(name: name, account_id: account_id, source_account_id: source_account_id, target_account_id: target_account_id, workspace_id: workspace_id, operation_type: operation_type)
      return if config_set_exist.blank?
      errors.add(:base, I18n.t('activerecord.errors.models.instance_management/config_set.attributes.name.taken'))
      throw(:abort)
    end

    def validate_target_account_acl
      # No need to validate acl for import set, during clone and migration
      return if Rails.env.test? || import_set? || clone_account? || workspace_migration?
      target_account_valid = InstanceManagement::TargetAccountValidator.new(self, { source_user_email_api_name: User.current&.api_name, validation_context: :export, source_workspace_mode: Account.current.multi_workspace_mode? }).validate_target_account
      return if target_account_valid
      throw(:abort)
    end

    def self.empty_config_sets_by_ws(ws_id)
      config_sets = Account.current.config_sets.where(
        workspace_id: ws_id,
        status: InstanceManagement::ConfigSet.statuses[:not_initiated],
        operation_type: InstanceManagement::ConfigSet.operation_types[:export_set],
        operation_context: [
          InstanceManagement::ConfigSet.operation_contexts[:selective_sync],
          InstanceManagement::ConfigSet.operation_contexts[:workspace_migration]
        ]
      )
      config_sets.find_each(batch_size: BULK_BATCH_SIZE) do |config_set|
        config_set.all_config_set_items.in_batches.delete_all
      end
    end

    def self.move_config_sets_from_gs_to_ws(ws_id)
      config_sets = Account.current.config_sets.where(
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
        operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync]
      )
      config_sets.find_each(batch_size: BULK_BATCH_SIZE) do |config_set|
        begin
          config_set.update(workspace_id: ws_id)
        rescue ActiveRecord::RecordNotUnique
          config_set.update(workspace_id: ws_id, name: "#{config_set.name} (Moved From Global Settings)")
        end
      end
    end
  end
end
