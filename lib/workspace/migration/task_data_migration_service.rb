# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module Workspace::Migration
  module TaskDataMigrationService
    include DataMigrationService

    def pre_migration_callbacks
      store_model_changes
      collect_task_state_changes if ola_enabled?
    end

    def migrate(attributes, callback = true)
      self.workspace_id = attributes[:workspace_id]
      self.group_id = attributes[:group_id]
      set_task_sequencing_params # method used to set false value for is_dependent_task and has_dependent_tasks keys instead of nil.
      pre_migration_callbacks unless callback
      collect_model_changes_v2 unless callback
      callback ? save!(touch: false) : update_columns(changed.index_with { |attr| send(attr) }) if changed?
      post_migration_callbacks unless callback
    end

    def post_migration_callbacks
      save_task_state if task_state&.changed?
    end

    def final_transaction_callback
      sync_with_central({}, true)
      update_es_index(true)
    end
  end
end
