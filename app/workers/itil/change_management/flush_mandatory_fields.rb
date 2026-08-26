module Itil::ChangeManagement
	class FlushMandatoryFields < BaseWorker
		sidekiq_options queue: :custom_field

		def perform args
			ActsAsTenant.current_tenant = Account.current
			StateMachine::StateTransition.where("entry_criteria IS NOT NULL".freeze).each do |state_transition|
				entry_criteria = state_transition.entry_criteria
				field_criteria = entry_criteria.detect { |m| m.is_a?(Hash) && m.key?("fields") }
				if field_criteria
					begin
						field_index = entry_criteria.index(field_criteria)
						args[:field_ids].each { |field_id| field_criteria["fields"].delete(field_id.to_s) }
						unless field_criteria["fields"].empty?
							entry_criteria[field_index] = field_criteria
						end
						state_transition.entry_criteria = entry_criteria
						state_transition.save!
					rescue => e
						puts "Error while flushing field - #{args[:field_id]} in state transition - #{state_transition.inspect}"
					end
				end
			end
		end
	end
end