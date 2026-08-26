# frozen_string_literal: true
module UtilityConcerns
  module CentralService
	extend ActiveSupport::Concern
  include SearchCentralMigration

	included do
		cattr_accessor :blueprint, :central_v2_target, :central_v2_options, :payload_version
		attr_accessor :modified_action_epoch_time
	end

	module ClassMethods
  # rubocop:disable Style/IfUnlessModifier:
		def central_publishable(options = {})
			unless options.delete(:formserv)
				commit_options = {if: :push_to_central_v2?, prepend: true}
				commit_options.merge!(on: options.delete(:on)) if options[:on]

				after_commit :push_to_central_v2, commit_options

				unless options.delete(:skip_model_tracking)
					set_callback :save, :after, :collect_model_changes_v2, if: :check_model_changes?, prepend: true
				end
			end

			class_variable_set(:@@central_v2_target, options.delete(:central_target))
			class_variable_set(:@@blueprint, options.delete(:blueprint))
			class_variable_set(:@@payload_version, options.delete(:payload_version))
			class_variable_set(:@@central_v2_options, options)
		end
	end

	# reused for V2. Can be made private
	def collect_model_changes
		@central_changes ||= {}
		@central_changes.merge!(@model_changes.clone) unless @model_changes.nil?
		if saved_changes?
			@central_changes.merge!(saved_changes.symbolize_keys)
		else
			@central_changes.merge!(changes.symbolize_keys)
		end
	end

	def collect_model_changes_v2
		collect_model_changes
	end

	def central_v2_operation
		if transaction_include_any_action?([:create])
			:create
		elsif destroyed?
			:destroy
		else
			:update
		end
	end

	# rubocop:disable Style/RedundantSelf: To be taken up while doing end to end testing
	def collect_properties_v2(options={})
		central_properties = self.blueprint.render_as_hash(self, view: :central_skeleton)
		@actor ||= Enrichment::Actor.new()
		operation = central_v2_operation
		action_epoch_time = self.modified_action_epoch_time || Time.now.utc
		params = {
			class_name: class_name,
			central_properties: central_properties,
			central_operation: operation,
			accept: true,
			mkp_accept: true,
			payload_type: options[:payload_type] || payload_type(operation),
			actor_payload: {
				id: @actor.id,
				name: @actor.name,
				type: @actor.type
			},
			action_epoch: action_epoch_time.to_f,
			event_timestamp: action_epoch_time.iso8601(3) ,
			event_info: options[:meta] ? event_info_for_central_v2.merge({meta: options[:meta]}) : event_info_for_central_v2
		}
		params[:actor_payload].merge!(original_user_id: @actor.original_user_id, original_user_name: @actor.original_user_name) if @actor.original_user_id
		system_changes = @central_changes&.delete(:system_changes) || []
		misc_changes = @central_changes&.delete(:misc_changes) || {}
		central_changes = @central_changes || {}
		self.modified_action_epoch_time = nil
		
		params[:central_changes] = {
			model_changes: central_changes,
			system_changes: system_changes,
			misc_changes: misc_changes
		}

		# Set resync flag in params
		params[:re_sync] = true if options[:re_sync]

		params
	end
	# rubocop:enable Style/RedundantSelf:

	# via_tools - mainly used for workspace data migration tool for activity service
	def sync_with_central(model_changes = {}, via_tools = false)
		properties = collect_properties_v2
		properties[:central_changes][:model_changes] = model_changes if model_changes.present?
		properties[:actor_payload].merge!({triggered_from: DataMigrationConstants::CENTRAL_EVENT_SOURCES[:migration_tools]}) if via_tools
		push_to_central_v2(properties)
	end

	def parse_model_changes(model_changes)
		model_changes
	end

	private

	def class_name
		self.class.name
	end

	def push_to_central_v2(params=collect_properties_v2)
		# can be extended to add custom_payload, eg. ML SAS
		# def push_to_central_v2
		# 	params = collect_properties_v2.merge!({custom_payload_type: 'custom_payload_type'})
		# 	super(params)
		# end
		# version is just to differentiate. not directly used in the payload.
		params[:event_uuid] = self.event_uuid || self.generate_event_id
		params[:event_info].merge!(api_to_central: api_to_central?(params[:payload_type]))
		re_sync = params.delete(:re_sync)
		check_publish_dependency = params.delete(:check_publish_dependency)
		params[:accept] = should_hypertrail_consume?(params[:central_operation], params[:central_changes][:model_changes])
		payload = {params: params, version: 2}
		if re_sync
			# enqueue re_sync payloads to separate worker
			SidekiqWorker.enqueue(FreshPipeReSync, payload)
		elsif check_publish_dependency
			payload[:dependency_retry_delay] = params.delete(:dependency_retry_delay) if params.key?(:dependency_retry_delay)
			SidekiqWorker.enqueue(PublishDependencyCheck, payload.merge(check_publish_dependency: check_publish_dependency))
		else
			LoadBalancedSidekiqWorker.enqueue(FreshPipe, payload)
		end
		FsLogger.central("euid:#{event_uuid}-#{params[:payload_type]},ruid:#{Thread.current[:message_uuid]},a:#{Account.current.id},id:#{params[:central_properties][:id]},pl:#{params[:payload_type]},fid:#{Account.current.freshid_account_id}")
	end

	def push_to_central_v2?
		true
	end

	# set true in specific models where central_publish depends on model_changes conditions
	def check_model_changes?
		push_to_central_v2?
	end

	def event_info_for_central_v2
		{
			ip_address: Thread.current[:client_ip],
			message_uuid: Thread.current[:message_uuid],
			service: 'fs-itildesk',
			approvals_writes_to_service_enabled: Account.current.approvals_writes_to_service?,
			itsm_approvals_cancellation_enabled: Account.current.try(:itsm_cancel_approvals?)
		}
	end

	def payload_type(operation)
		"#{central_v2_target}_#{operation}"
	end

	def api_to_central?(payload_type)
		global_search_central_migration?(payload_type) || analytics_search_central_migration?(payload_type)
	end

	def should_hypertrail_consume?(action = nil, model_changes = nil)
		true
	end
  end
end
