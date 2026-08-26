# frozen_string_literal: true
# rubocop:disable Style/ClassAndModuleChildren, Cop/CopDisableFinder
module Workspace::Migration
  module TicketDataMigrationService
    include DataMigrationService

    def update_field_associations(callback)
      items_to_save = []
      items_to_save << flexifield if flexifield&.changed?
      items_to_save << multi_select_values if multi_select_values&.changed?
      items_to_save << non_filterable_data if non_filterable_data&.changed?
      items_to_save << additional_data if additional_data&.changed?
      save_associations(items_to_save, callback)
    end

    def save_associations(items_to_save, callback)
      if callback
        items_to_save.each { |item| item.save!(touch: false) }
      else
        items_to_save.each { |item| item.update_columns(item.changed.index_with { |attr| item.send(attr) }) if item.changed? }
      end
    end

    def pre_migration_callbacks
      set_ticket_type
      set_sla_policy
      # to reset business_calendar_id with respect to the target workspace
      BusinessCalendar.execute(group, self) {}
    end

    def post_migration_callbacks(model_changes, via_tools)
      update_associated_tasks
      update_schema_less_ticket
    end

    def final_transaction_callback
      sync_with_central({}, true)
      analytics_sync_child_models
      update_es_index(true)
    end
  end
end
