# frozen_string_literal: true

module InstanceManagement
  class ConfigSetItem < ApplicationRecord
    include SanitizeSetter
    include InstanceManagement::CommonHelperMethods

    self.table_name = :config_set_items
    self.primary_key = :id

    belongs_to_account
    belongs_to :config_set, class_name: 'InstanceManagement::ConfigSet', inverse_of: :config_set_items

    enum action_type: { evaluating: 0, addition: 1, updation: 2, deletion: 3}
    enum status: { not_processed: 0, completed: 1, system_failed: 2, validation_failed: 3, partially_completed: 4, permission_failed: 5 }

    store :additional_data, accessors: %i[export_exceptions], coder: JSON
    store :additional_data, accessors: %i[unresolved_dependencies], coder: JSON
    store :additional_data, accessors: %i[import_exceptions], coder: JSON

    sanitize_setter :title, :validation_message

    scope :executable, -> { where.not(status: InstanceManagement::ConfigSetItem.statuses[:completed]) }
    scope :non_completed, -> { where.not(status: InstanceManagement::ConfigSetItem.statuses[:completed]) }

    before_create :set_default_values

    def configuration
      InstanceManagement::InstanceConfiguration.find_by(
        entity_api_name: entity_api_name,
        workspace_api_name: workspace_api_name,
        module_type: module_type
      )
    end

    private

    def set_default_values
      self.action_type ||= InstanceManagement::ConfigSetItem.action_types[:evaluating]
      self.status ||= InstanceManagement::ConfigSetItem.statuses[:not_processed]
      self.created_by ||= User.current.try(:id)
      self.updated_by ||= User.current.try(:id)
    end
  end
end
