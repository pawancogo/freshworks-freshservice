# frozen_string_literal: true
module Ticket::TicketField::Memcache

	include MemcacheKeys

	PICKLIST_KEYS = { "default_ticket_type" => :account_ticket_types }

	def clear_picklist_cache
		memcache_key = PICKLIST_KEYS[self.field_type]
		MemcacheKeys.delete_from_cache(MemcacheKeys.key(memcache_key, self.account_id))  if memcache_key
	end

	def clear_cache
		account_id = Account.current.id
		Rails.logger.info("Ticket::TicketField::Memcache: field cache data before drop for account_id: #{account_id}, field_data: #{Account.current.ticket_fields_from_cache&.map(&:name)}")
		[:ticket_custom_dropdown_fields, :ticket_nested_fields, :ticket_fields, :ticket_flexifields,
			:ticket_date_column_to_config, :ticket_multi_select_fields, :all_ticket_custom_fields, :ticket_event_fields, :ticket_picklist_data, :category_picklist_data, :section_fields_with_field_value_mapping, :ticket_picklist_data_by_pickable, :all_ticket_fields_from_cache, :ticket_type_fields].each do |key|
			delete_from_memcache(key,account_id)
		clear_workspace_cache
		end
	end

	def clear_nested_ticket_fields_cache
		account_id = Account.current.id
		[:ticket_nested_fields, :ticket_fields, :all_ticket_custom_fields].each do |key|
			delete_from_memcache(key, account_id)
		end
		clear_workspace_cache
	end

	def clear_ms_ticket_fields_cache
		Account.current.clear_ticket_multi_select_fields_from_cache
	end

	def delete_from_memcache(key,account_id)
		key = MemcacheKeys.key(key, account_id)
		MemcacheKeys.delete_from_cache key
	end

	def clear_section_fields_cache
		MemcacheKeys.delete_from_cache(MemcacheKeys.key(:section_fields_with_field_value_mapping, self.account_id))
	end

  def clear_workspace_cache
  	workspace_id = Workspace.single_workspace_mode ? Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : (Workspace.current.try(:display_id) || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: workspace_id)
    if Workspace.current.blank?
      Account.current.workspaces_from_cache.each do |workspace|
        workspace.clear_ticket_fields_from_cache
      end
    else
      Workspace.current.clear_ticket_fields_from_cache
    end
  end
end