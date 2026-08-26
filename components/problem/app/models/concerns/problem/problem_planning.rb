module Problem::ProblemPlanning
	extend ActiveSupport::Concern

	included do

		unhtml_it :description
		xss_sanitize  only: [:description_html], html_sanitize: [:description_html]

		has_many_attachments
		belongs_to_account
		belongs_to :problem

		delegate :update_es_index, :to => :problem, :allow_nil => true

		include Itil::SaveModelChanges
		after_commit :update_problem_payload_to_central
		after_commit :send_live_trigger_updates

		include ::Itil::Activities
	end

	def parent
		problem
	end

	private

	def es_index_fields_changed?
		should_push_to_central_es? && (generate_event_uuid; true)
	end

	def generate_activity_hash
		{
			initial: {
				owner: User.current,
				description: "itil.activities.#{activity_new}.long",
				short_desc: "itil.activities.#{activity_new}.short",
				activity_data: {},
				log_for: problem
			},
			destroyed: {
				owner: User.current,
				description: "itil.activities.#{activity_delete}.long",
				short_desc: "itil.activities.#{activity_delete}.short",
				activity_data: {},
				log_for: problem
			}
		}
	end

	def current_operation
		@current_operation ||= begin
			if transaction_include_any_action?([:create])
				'created'
			elsif transaction_include_any_action?([:destroy])
				'deleted'
			else
				'updated'
			end
		end
	end

	def generate_event_uuid
 	  problem.event_uuid ||= generate_event_id
 	end

	def update_problem_payload_to_central
		return unless should_push_to_central_es?
		analysis_fields = Itil::ProblemConstants.analysis_names_keys
		problem.push_association_to_central({ analysis_section: {current_operation => analysis_fields.detect { |a| a == name }.to_s }})
	end

	def send_live_trigger_updates
		return unless problem.eligible_for_webhook?("problem_update")
		problem.push_to_central_for_whaas_external(build_webhook_payload)
	end

	def build_webhook_payload
		wb_payload = { analysis_fields: {} }
		wb_payload[:analysis_fields][name] = get_update_json_val_for_webhook
		wb_payload
	end

	def get_update_json_val_for_webhook
		from_val = current_operation.eql?('created') ? nil : Enrichment::Constant::DONT_CARE_VALUE
		to_val = current_operation.eql?('deleted') ? nil : Enrichment::Constant::MODIFIED_FIELD
		{ description: {
			from: from_val,
			to: to_val
		} }
	end

	def should_push_to_central_es?
	  if defined?(@should_push_to_central_es)
	    @should_push_to_central_es
	  else
	    @should_push_to_central_es = (current_operation != 'updated') || model_changes.key?(:description) || model_changes.key?(:description_html)
	  end
	end
end
