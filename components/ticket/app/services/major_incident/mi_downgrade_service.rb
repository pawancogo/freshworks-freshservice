# frozen_string_literal: true

module MajorIncident
  class MiDowngradeService < MajorIncidentFixtureService
    include Import::CustomField
    include Redis::OthersRedis

    def call
      begin
        delete_mi_choice_on_downgrade
        soft_delete_mi_tickets
        remove_seeded_views
        clear_seeded_major_incident_closure_rule
        clear_cache_for_mi
        update_account_data_version
      rescue => e
        Rails.logger.error "Error while downgrade account MiDowngradeService #{e.message}"
      end
    end

    private

    def soft_delete_mi_tickets
      store_ticket_ids_in_redis_to_restore

      # Find all active major incident tickets for the current account
      # Soft delete the found tickets by updating the 'deleted' attribute
      current_account.tickets.major_incidents.active.update_all_in_batches({ deleted: true }, nil, { exec_method_name: { send_to_esv2_and_central: [true] } })
    end

    def store_ticket_ids_in_redis_to_restore
      mi_ticket_ids = current_account.tickets.major_incidents.active.ids

      Rails.logger.info("List of MI ticket IDs to soft delete: #{mi_ticket_ids}")
      redis_key = Redis::RedisKeys.key(:major_incident_retention_ticket_ids, current_account.id)

      # Store the deleted ticket IDs in Redis without expiration
      set_others_redis_key(redis_key, mi_ticket_ids, false)
    end

    def delete_mi_choice_on_downgrade
      it_like_workspaces.each do |workspace|
        workspace.make_current
        disable_mi_choice
      ensure
        Workspace.reset_current
      end
      picklist_value = current_account.ticket_types_from_cache.detect { |f| f[:value] == TicketConstants::MAJOR_INCIDENT }
      picklist_value.destroy! if picklist_value
    end

    def disable_mi_choice
      picklist_value = account_mi_picklist
      mapping = default_ticket_type.field_choice_ws_mappings.find_by(workspace_id: Workspace.current.display_id)
      return if mapping.nil? || picklist_value.nil?
      Rails.logger.info("disable_mi_choice: picklist_value #{picklist_value.display_id} and current_passed_context #{Workspace.current.display_id}")
      Rails.logger.info("disable_mi_choice: mapping #{mapping.id}")
      choice_options = JSON.parse(mapping.choice_options)
      choice_options['enabled_choices'].delete(picklist_value.display_id) if picklist_value
      mapping.choice_options = JSON.dump(choice_options)
      mapping.save!
    end

    def remove_seeded_views

      filters = current_account.ticket_filters.where(
        "data LIKE '%:data_hash: \n- condition: ticket_type\n  operator: is\n  value: Major Incident\n- condition: workspace_id\n  operator: is\n  value: %'
         AND data LIKE '%condition: spam\n  operator: is\n  value: false\n- condition: deleted\n  operator: is\n  value: false\n'")

      filters.destroy_all
    end

    def clear_seeded_major_incident_closure_rule
      it_like_workspaces.each do |workspace|
        workspace.make_current
        clear_major_incident_config_for_workspace
      ensure
        Workspace.reset_current
      end
    end

    def clear_major_incident_config_for_workspace
      existing_config = ::Config.ws_closure_rules_ticket_config(Workspace.current)
      existing_config[:ticket].delete(:major_incident)
      existing_config[:workspace] = Workspace.current
      ::Config.ws_closure_rules_ticket = existing_config
    end
  end
end
