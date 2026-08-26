# frozen_string_literal: true
module Itil::ChangePlanning
	extend ActiveSupport::Concern

	included do
		unhtml_it :description
		xss_sanitize  only: [:description_html], html_sanitize: [:description_html]

		has_many_attachments
		belongs_to_account
		belongs_to :change

		delegate :update_es_index, to: :change, allow_nil: true

		accepts_nested_attributes_for :attachments

		include Itil::SaveModelChanges

		after_commit :update_change_payload_to_central
		after_commit :send_live_trigger_updates
		after_commit :enqueue_change_risk_assessment_worker, if: -> { Account.current.itsm_change_risk_mgmt? }

		include ::Itil::Activities
	end

	def to_mob_json
		result = as_json(Itil::Change::PLANNING_MOB_JSON)
		result["planning_details"] = as_json(Itil::Change::PLANNING_MOB_JSON_V2).values.first
		result
	end

	def label # for nmobile response
		Itil::ChangeConstants.analysis_names_hash[name.to_s]
	end

	def parent
		change
	end

	private

		def generate_activity_hash
			{
				initial: {
					owner: User.current,
					description: "itil.activities.#{activity_new}.long",
					short_desc: "itil.activities.#{activity_new}.short",
					activity_data: {},
					log_for: change
				},
				destroyed: {
					owner: User.current,
					description: "itil.activities.#{activity_delete}.long",
					short_desc: "itil.activities.#{activity_delete}.short",
					activity_data: {},
					log_for: change
				}
			}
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

		def update_change_payload_to_central
			planning_fields = Account.current.change_planning_fields_from_cache
			operation = current_operation
			return if operation.eql?('updated') && !(self.model_changes.key?(:description) || self.model_changes.key?(:description_html))
			label_name = name.eql?(:change_review) ? Itil::ChangeReview::REVIEW_NOTES : planning_fields.detect { |a| a.name == name.to_s }.label
			change.push_association_to_central(User.current.present? ? { planning_section: {operation => label_name }} : {})
		end

		def send_live_trigger_updates
			return unless change.eligible_for_webhook?("change_update")
			change.push_to_central_for_whaas_external(build_webhook_payload)
		end

		def build_webhook_payload
			field_from_cache = Account.current.change_planning_fields_from_cache.detect { |f| f.name.eql?(name.to_s) }
			return nil if field_from_cache.nil?
			wb_payload = { planning_fields: {} }
			if field_from_cache.field_type.include?('default')
				target = field_from_cache.api_name
				wb_payload[:planning_fields][target.to_sym] = get_update_json_val_for_webhook
			else
				target = field_from_cache.name[0..(field_from_cache.name.rindex('_')) - 1]
				wb_payload[:planning_fields][:custom_fields] = {}
				wb_payload[:planning_fields][:custom_fields][target.to_sym] = get_update_json_val_for_webhook
			end
			wb_payload
		end

		def get_update_json_val_for_webhook
			from_val = current_operation.eql?('created') ? nil : Enrichment::Constant::DONT_CARE_VALUE
			to_val = current_operation.eql?('deleted') ? nil : Enrichment::Constant::MODIFIED_FIELD
			{ description_html: {
				from: from_val,
				to: to_val
			} }
		end

		def enqueue_change_risk_assessment_worker
		  change.enqueue_risk_assessment_worker
		end
end
