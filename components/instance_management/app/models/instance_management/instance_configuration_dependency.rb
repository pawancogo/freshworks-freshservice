# frozen_string_literal: true
module InstanceManagement
  class InstanceConfigurationDependency < ApplicationRecord
    self.table_name = :instance_configuration_dependencies
    self.primary_key = :id

    belongs_to_account
    belongs_to :configuration, class_name: 'InstanceManagement::InstanceConfiguration', inverse_of: :dependencies
    belongs_to :dependent_configuration, class_name: 'InstanceManagement::InstanceConfiguration', inverse_of: :references

    # We are using active record import for this model in multiple places: compute_dependencies_worker and store_dependencies_worker
    # When callbacks are introduced, we should explicitly call them wherever import method is invoked.
  end
end
