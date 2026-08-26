module Release::ReleasePlanning
	extend ActiveSupport::Concern

	included do
		unhtml_it :description
		xss_sanitize  only: [:description_html], html_sanitize: [:description_html]

		has_many_attachments
		belongs_to_account
		belongs_to :release

		delegate :generate_event_id, to: :release, allow_nil: true
		delegate :update_es_index, to: :release, allow_nil: true

		include Itil::SaveModelChanges

		include ::Itil::Activities
		after_commit :update_release_payload_to_central
	end

	private

	def update_release_payload_to_central
		return if release.previous_changes[:id] # checking whether it has been created during release creation. For now we are skipping the planning field create push to central along with releases create
		operation = current_operation
		return if operation.eql?('updated') && !(model_changes.key?(:description) || model_changes.key?(:description_html))
		release.push_association_to_central(User.current.present? ? { planning_section: {operation => name.to_s }} : {})
	end

	def current_operation
		if transaction_include_any_action?([:create])
			'created'
		elsif transaction_include_any_action?([:destroy])
			'deleted'
		else
			'updated'
		end
	end
		def generate_activity_hash
			{
				initial: {
					owner: User.current,
					description: "itil.activities.#{activity_new}.long",
					short_desc: "itil.activities.#{activity_new}.short",
					activity_data: {},
					log_for: release
				},
				destroyed: {
					owner: User.current,
					description: "itil.activities.#{activity_delete}.long",
					short_desc: "itil.activities.#{activity_delete}.short",
					activity_data: {},
					log_for: release
				}
			}
		end
end