class PriorityMatrix < ApplicationRecord
	include ::UtilityConcerns::CentralService

	self.table_name = "priority_matrix" 
	self.primary_key = :id

	belongs_to_account
	belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
	
	after_commit :clear_cache, on: [:update, :destroy]

	central_publishable central_target: :priority_matrix, blueprint: PriorityMatrixBlueprint

	def priority_values
		val = read_attribute(:priority_values)
		val.is_a?(String) ? JSON.parse(val) : val
	end

	def priority_values=(value)
		write_attribute(:priority_values, value.to_json) unless value.nil?
	end

	def clear_cache
		key = MemcacheKeys.multi_key(:priority_matrix, account_id, workspace_id)
		MemcacheKeys.delete_from_cache(key)
	end

	private

		def check_model_changes?
			true
		end

		def push_to_central_v2?
			@central_changes.present?
		end
end
