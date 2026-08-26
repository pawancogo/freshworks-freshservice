# frozen_string_literal: true

class Current
	THREAD_KEYS = [:parent_tkt_id, :ff_columns, :has_successor_tickets, :api_v1, :wf_process_id, :wf_jid, :wf_locked, :exec_wf_count, :wf_main_event]

	def self.private_api?
		RequestStore[:private_api]
	end

	def self.private_api=(value)
		RequestStore[:private_api] = value
	end

  def self.native_mobile?
    RequestStore[:native_mobile]
  end

  def self.native_mobile=(value)
    RequestStore[:native_mobile] = value
  end

  def self.channel_api?
    RequestStore.read(:channel_api)
  end

	# To avoid caching issue in the same thread, Account.id is added to configs_store of request store.
	# The caching issue happened in model, when tried to forget prod and sandbox users in same thread.
	def self.configs(workspace_id = nil)
		current_key = workspace_id.present? ? "configs_store_#{Account.current.id}_#{workspace_id}".to_sym : "configs_store_#{Account.current.id}".to_sym
		return RequestStore[current_key] if RequestStore.exist?(current_key)
		RequestStore[current_key] = {}
	end

	def self.clear_configs_for(config_key, workspace_id = nil)
		current_key = workspace_id.present? ? "configs_store_#{Account.current.id}_#{workspace_id}".to_sym : "configs_store_#{Account.current.id}".to_sym
		return unless RequestStore.exist?(current_key)
		RequestStore[current_key].delete(config_key)
	end

	def self.api_translate?
		RequestStore[:api_translate]
	end

	def self.api_translate!
		RequestStore[:api_translate] = true
	end

	def self.add_item_key
		RequestStore[:add_item_key]
	end

  	def self.add_item_key=(value)
		RequestStore[:add_item_key] = value
	end

	def self.wf_event_trigger_ids
		RequestStore.store[:"wf_event_trigger_ids"]
	end

	def self.wf_event_trigger_ids=(value)
		RequestStore.store[:"wf_event_trigger_ids"] = value
	end

	def self.agent_group_list=(value)
		RequestStore.store[:agent_group_list] = value
	end

	def self.agent_group_list
		RequestStore.store[:agent_group_list]
	end

	def self.escalation_agent_group_list=(value)
		RequestStore.store[:escalation_agent_group_list] = value
	end

	def self.escalation_agent_group_list
		RequestStore.store[:escalation_agent_group_list]
	end

	def self.original_user=(value)
		RequestStore.store[:original_user] = value
	end

	def self.original_user
		RequestStore.store[:original_user]
	end

	def self.workspace_creation_seeding=(value)
		RequestStore.store[:workspace_creation_seeding] = value
	end

	def self.account_creation_seeding=(value)
		RequestStore.store[:account_creation_seeding] = value
	end

	def self.workspace_creation_seeding
		RequestStore.store[:workspace_creation_seeding]
	end

	def self.account_creation_seeding?
		!!RequestStore.store[:account_creation_seeding]
	end

	THREAD_KEYS.each do |thread_key|

		define_singleton_method :"#{thread_key}" do
			RequestStore.store[thread_key]
		end

		define_singleton_method :"#{thread_key}=" do |thread_value|
			RequestStore.store[thread_key] = thread_value
		end

	end
end
