module Admin::WorkflowsHelper
  include Cmdb::CiTypesHelper
  include SubscriptionAdmin::SubscriptionHelper
	include Workflow::NodeLimitHelper

  ALL_ASSETS_ID = 0
	MAX_RANDOM = 99_999_999

  def get_max_keys
    # Use method get_max_keys_for_subflow_def when required to configure subflow def max input/output keys at account level
    Workflow::SubflowDef::MAX_KEYS
  end

	def get_max_keys_for_subflow_def
		redis_key = Redis::RedisKeys::SUBFLOW_DEF_VARIABLES_MAX_LIMIT % { account_id: Account.current.id }
		value = BaseRedis.get_key(redis_key)
		return Workflow::SubflowDef::MAX_KEYS if value.nil?
		value
	end

	def load_asset_types
		@asset_types ||= {}.tap{|h| Cmdb::CiType.find_from_cache(:all).each{|ci| h[ci.id]=ci.label}}
	end

	def get_subflow_id_for_node(subflow_id, parent_subflow_id, node)
		# This will handle multiple different or same subflows present in one workflow
		return node.node_mapping.subflow_id if subflow_id.nil? && node.node_mapping.present?
		return subflow_id if node.node_mapping.subflow_id == parent_subflow_id
		node.node_mapping.subflow_id
	end

	# rubocop:disable all
	def build_workflow_blocks_and_nodes(current_scoper, workflow, cloned_workflow, subflow_id, parent_subflow_id)
		composite_workflow = Workflow::ModuleFactory.get_composite_workflow(workflow)
		cloned_composite_workflow = Workflow::ModuleFactory.get_composite_workflow(cloned_workflow)
		workflow_audit_required = workflow.instance_variable_get(:@dont_audit_draft)
		composite_workflow.blocks.each do |event|			
			cloned_event = cloned_composite_workflow.build_block(event.attributes.slice("wf_node", "data", "flow", "label", "input_data", "output_data", "loop_data"))
			cloned_event.additional_config = event.additional_config
			cloned_event.workspace_id = event.workspace_id unless cloned_composite_workflow.subflow?
			cloned_event.instance_variable_set(:@dont_audit_draft, workflow_audit_required)

			event.nodes.each do |node|
				cloned_node = cloned_event.nodes.build(node.attributes.slice("wf_node", "data", "label"))
				cloned_node.instance_variable_set(:@dont_audit_draft, workflow_audit_required)
				cloned_node.additional_config = node.additional_config
				cloned_node.build_node_mapping(subflow_id: get_subflow_id_for_node(subflow_id, parent_subflow_id, node)) if Account.current.er_subflows? && node_type(cloned_node.wf_node) == :subflow && node.node_mapping.present?
				if Account.current.er_wf_loop_node? && node_type(cloned_node.wf_node) == :loop_block && node.node_mapping.present?
					cloned_node.build_node_mapping({})
					if Account.current.loop_blocks_enabled?
						node.node_mapping.workflow.instance_variable_set(:@dont_audit_draft, workflow_audit_required)
						cloned_node.node_mapping.workflow = clone_workflow_data(current_scoper, node.node_mapping.workflow, subflow_id, parent_subflow_id, false)
					else
						cloned_node.node_mapping.subflow_id = node.node_mapping.subflow_id
					end
				end
			end
		end
	end

	def create_cloned_workflow(current_scoper, workflow, cloned_workflow, subflow_id, parent_subflow_id, set_parent_id, versioning)
		Rails.logger.info "Cloning workflow data for id #{workflow&.id}"
		cloned_workflow.additional_config[:asset_type_id] = params[:asset_type_id].to_i if !versioning && params[:asset_type_id].present? && cloned_workflow.module_type == "configitem" && workflow.additional_config.dig(:asset_type_id) == Admin::WorkflowsHelper::ALL_ASSETS_ID
		# During subflow publish, the child workflow of parent also needs to be updated with cloned workflow as parent
		# If updated here, multiple child will be present for the parent workflow
		# So not updating parent id initially
		cloned_workflow.parent_id = workflow.id if set_parent_id
		build_workflow_blocks_and_nodes(current_scoper, workflow, cloned_workflow, subflow_id, parent_subflow_id)
		update_workflow_v1_redis_keys(true, cloned_workflow.id) if Account.current.api_v1_deprecated_wf_feature? && cloned_workflow.additional_config&.dig(:has_v1_api).present?
		cloned_workflow
	end

	def clone_workflow_data(current_scoper, workflow, subflow_id = nil, parent_subflow_id = nil, set_parent_id = true, versioning = true)
		# subflow_id will be passed for system clone during subflow publish
		# For user creating clone of a workflow or creating a version of workflow, subflow id will be filled from existing node mapping
		Rails.logger.info "Cloning workflow data"
		
		cloned_workflow = current_scoper.build(
			{
				name: get_workflow_name(workflow, versioning),
				description: get_workflow_description(workflow, versioning),
				additional_config: workflow.additional_config,
				workflow_type: workflow.workflow_type
			}
		)
		cloned_workflow.module_id = workflow.module_id
		cloned_workflow.workspace_id = workflow.workspace_id
		create_cloned_workflow(current_scoper, workflow, cloned_workflow, subflow_id, parent_subflow_id, set_parent_id, versioning)
	end

	def check_and_create_version_for_draft
		workflow_id = @workflow.id
		@cloned_workflow = Account.current.workflows.find_by(parent_id: workflow_id)
		@workflow.instance_variable_set(:@dont_audit_draft, true) # set not to push workflow version create events to central
		if @cloned_workflow.nil?
			@cloned_workflow = clone_workflow_data(scoper, @workflow)
			@cloned_workflow.save!
		end
	end

	def get_loop_workflow_name(name)
		"#{name.split(' - ', 3).first(2).join(' - ')} - #{rand(MAX_RANDOM)}"
	end

	def get_workflow_name(workflow, versioning)
		if workflow.workflow_type == Workflow::TYPES[:loop_block]
			get_loop_workflow_name(workflow.name)
		elsif versioning
			workflow.name
		elsif !params.nil?
			params[:name]
		else
			''
		end			
	end

	def get_workflow_description(workflow, versioning)
		if versioning
			workflow.description
		elsif !params.nil?
			params[:description]
		else
			''
		end
	end
	# rubocop:enable all

	def get_child_workflow_ids(workflow_ids)
		Account.current.workflows.where(parent_id: workflow_ids).ids
	end

	# Subflow workflow IDs referenced by subflow nodes on the base canvas, plus subflow nodes on
	# the workflow attached to each top-level loop node (+node_mapping.workflow+). Intentionally
	# one level of loop nesting only—not recursive into loops inside loop workflows. Used so
	# archived parents still hydrate subflowsMeta for IDs that SubflowPublish does not remap
	# (archived dependents are skipped in Workflow::SubflowPublish#update_dependencies).
	#
	# Uses WfBase#nodes scopes (subflows / loops) instead of walking composite blocks, consistent
	# with e.g. #plan_action_invalid? and Workflow::ClearSubflowApprovals. For loop nodes,
	# nested canvases live on node_mapping.workflow (the loop workflow), not on node_mapping.
	def get_referenced_subflow_ids(workflow)
		workflow.nodes.subflows
						.joins(:node_mapping)
						.where.not(workflow_node_mappings: { subflow_id: nil })
						.distinct
						.pluck('workflow_node_mappings.subflow_id')
	end

	def collect_canvas_referenced_subflow_ids(composite_workflow)
		ids = []
		ids.concat(
			get_referenced_subflow_ids(composite_workflow.workflow_base)
		)
		composite_workflow.workflow_base.nodes.loops.includes(:node_mapping).find_each do |loop_node|
			mapping = loop_node.node_mapping
			next if mapping.blank? || mapping.workflow.blank?
			ids.concat(
				get_referenced_subflow_ids(mapping.workflow)
			)
		end
		ids.compact.uniq
	end

	def get_referenced_workflow_ids(subflow_id)
		Workflow::WorkflowNodeMapping
			.joins(:node)
			.where(subflow_id: subflow_id)
			.pluck('workflow_nodes.workflow_id')
			.compact
			.uniq
	end

	def fetch_referenced_workflow_ids(subflow_id)
		# Get initial workflow IDs that reference this subflow
		workflow_ids = get_referenced_workflow_ids(subflow_id)

		# Find which of these are loop workflows
		loop_workflow_ids = Account.current.all_loop_blocks.where(id: workflow_ids).ids
		return workflow_ids if loop_workflow_ids.empty?

		# Get non-loop workflows + workflows referenced by loop workflows
		non_loop_workflow_ids = workflow_ids - loop_workflow_ids
		nested_workflow_ids = get_referenced_workflow_ids(loop_workflow_ids)

		(non_loop_workflow_ids + nested_workflow_ids).uniq
	end

	def fetch_parent_loop_workflow_ids(subflow_id)
		workflow_ids = get_referenced_workflow_ids(subflow_id)
    loop_workflow_ids = Account.current.all_loop_blocks.where(id: workflow_ids).ids
		return [] if loop_workflow_ids.empty?
		get_referenced_workflow_ids(loop_workflow_ids)
	end

	def fetch_referenced_scheduled_workflow_ids(subflow_id)
		workflow_ids = fetch_referenced_workflow_ids(subflow_id)
		Account.current.workflows
			.where(id: workflow_ids)
			.where.not(status: Workflow::STATES[:archive])
			.where(workflow_type: Workflow::TYPES[:scheduled].first..Workflow::TYPES[:scheduled].last)
	end

	def enque_worker_for_dependent_workflows(workflow_id, parent_workflow_id)
		workflow_ids = fetch_referenced_workflow_ids(parent_workflow_id)
		workflow_ids += get_child_workflow_ids(workflow_ids)
		return if workflow_ids.empty?
		set_non_editable_workflows_in_redis(workflow_id, workflow_ids)
		Rails.logger.info "Enqueuing SubflowPublish worker for workflow id #{workflow_id} with dependent workflows: #{workflow_ids.join(', ')}"
		SidekiqWorker.enqueue(Workflow::SubflowPublish, { subflow_id: workflow_id, current_user_id: User.current.id, workspace_id: Workspace.current.display_id })
	end

	def get_non_editable_workflows_from_redis
		redis_key = Redis::RedisKeys::NON_EDITABLE_WORKFLOWS % { account_id: Account.current.id }
		value = BaseRedis.get_key(redis_key)
		return {} if value.nil?
		JSON.parse(value)
	end

	def set_non_editable_workflows_in_redis(subflow_id, workflow_ids)
		redis_key = Redis::RedisKeys::NON_EDITABLE_WORKFLOWS % { account_id: Account.current.id }
		value = get_non_editable_workflows_from_redis
		value[subflow_id.to_s] = workflow_ids.uniq
		BaseRedis.set_key_and_expiry(redis_key, value.to_json, 60.minutes)
	end

	def remove_non_editable_workflow_in_redis(subflow_id)
		redis_key = Redis::RedisKeys::NON_EDITABLE_WORKFLOWS % { account_id: Account.current.id }
		value = get_non_editable_workflows_from_redis
		return if value.empty?
		value.delete(subflow_id.to_s)
		BaseRedis.remove_key(redis_key) and return if value.empty?
		BaseRedis.set_key_and_expiry(redis_key, value.to_json, BaseRedis.get_expiry(redis_key))
	end

	def task_parent_entities
		return Va::TaskWfAutomationDefinition::TASK_PARENT.slice(Va::TaskWfAutomationDefinition::TASK_PARENT_INVERTED[:ticket]) if !Workspace.current.itil_enabled? || User.current.business_agent?
		Va::TaskWfAutomationDefinition::TASK_PARENT
	end

	def get_downgrade_warning_message(workflow)
		return get_downgrade_banner_message(workflow) if Account.current.er_subflows?
		return t('admin.workflow.business_object_warning') if (Account.current.in_bo_grace_period? || non_admin_downgrade_banner?) && workflow.nodes.readers.present?
		""
	end

	def get_downgrade_banner_message(workflow)
		reader_warning = workflow.nodes.readers.exists? && !Account.current.business_object_enabled?
		subflow_warning = workflow.nodes.subflows.exists? && !Account.current.subflows_enabled?
		loop_exists = workflow.nodes.loops.exists?
		loop_warning = loop_exists && !Account.current.loop_blocks_enabled?
		if Account.current.er_wf_loop_node?
			return t('admin.workflow.business_object_subflow_loop_downgrade_warning') if reader_warning || subflow_warning || loop_warning
			return t('admin.workflow.loop_deletion_warning') if loop_exists && Account.current.loop_blocks_in_grace_period?
			""
		elsif reader_warning || subflow_warning
			t('admin.workflow.business_object_subflow_downgrade_warning')
		else
			""
		end
	end

	# Need to verify republish scenario from both ends
	def create_im_workflow(workflow, parent_workflow, selective_sync = true)
		new_record = workflow.new_record?
		ActiveRecord::Base.transaction do
			if non_draft(parent_workflow)
				parent_position = parent_workflow.position
				archive_parent(parent_workflow)
				workflow.parent_id = parent_workflow.id
				workflow.position = parent_position if selective_sync
			elsif parent_workflow.id.present? && parent_workflow.draft?
				parent_workflow.destroy
			end
			workflow.position ||= scoper.maximum(:position).to_i + 1 if workflow.active? && selective_sync
			workflow.save!
		end
		im_publish_to_central(workflow, new_record)
	end

	def im_publish_to_central(workflow, new_record)
		return unless workflow.active?
		wf = Account.current.workflows.find_by(id: workflow.id)
		return if wf.blank?
		if new_record
			central_props = wf.collect_properties_v2
			central_props[:central_properties][:first_workflow] = true
			central_props[:central_changes][:model_changes][:status] = [Workflow::STATES[:draft], Workflow::STATES[:active]]
			wf.safe_send(:push_to_central_v2, central_props)
		else
			wf.safe_send(:push_to_central_v2)
		end
	end

	def archive_parent(parent_workflow)
		return if parent_workflow.blank?
		parent_workflow.assign_attributes({status: Workflow::STATES[:archive],
                                   position: nil,
                                   api_name: "#{parent_workflow.name}_#{Time.now.utc.to_i}",
                                   name: parent_workflow.name.concat(" - old #{Time.now.utc.to_fs(:db)}")})
		parent_workflow.save!
	end

	def non_draft(workflow)
		workflow.id.present? && !workflow.draft?
	end

  def workflow_type_translation_key(type)
    case type.to_s
    when 'event'
      'admin.workflow.sidebar.event_based_workflow'
    when 'schedule'
      "admin.workflow.sidebar.scheduled_workflow"
    else
      "admin.workflow.sidebar.subflow"
    end
  end

	def get_restore_error_message(workflow)
		workflows = workflow.fetch_matched_workflow
		return "" if workflows.empty?
		return "" if workflows.first&.active?
		I18n.t("activerecord.errors.models.workflow/wf_base.attributes.name.already_exist")
	end

	def get_latest_node_range(subflow)
		aggregated_node_range = {}
		child_composite = Workflow::ModuleFactory.get_composite_workflow(subflow)
	    child_composite.blocks.each do |block|
	      next if block.flow.blank? || block.wf_node.blank?
	      latest_nodes(block.flow, block.wf_node).each do |t, id|
	        aggregated_node_range[t] = id if aggregated_node_range[t].nil? || id > aggregated_node_range[t]
	      end
	    end
	    aggregated_node_range
	end

	def latest_nodes(flow, node_id, visited = Set.new, result = {})
		return result if visited.include?(node_id)
		visited << node_id
		if (t = node_type(node_id))
			result[t] = node_id if result[t].nil? || node_id > result[t]
		end
		value = flow[node_id]
		case value
		when Hash
			value.values.each { |child| latest_nodes(flow, child, visited, result) }
		when Integer
			latest_nodes(flow, value, visited, result)
		end
		result
	end
	def invalid_event_configuration?(event, workflow)
		return unless workflow.scheduled? && event[:data].present? && event[:data][:schedule_data].present?
		return unless event[:data][:schedule_data].is_a?(Hash) && event[:data][:schedule_data].key?("type") && event[:data][:schedule_data]["type"].to_i == Workflow::SCHEDULE_TYPES[:once]
		scheduled_data = Workflow::ScheduleData.new(event[:data][:schedule_data])
		scheduled_data.next_occurrence.iso8601 < scheduled_data.timezone.now
	end

	def plan_action_invalid?(workflow)
		reader_nodes = workflow.nodes.readers
		subflow_nodes = workflow.nodes.subflows
		loop_nodes = workflow.nodes.loops
		return I18n.t('admin.workflow.workflow_activation_not_allowed') if reader_nodes.present? && !Account.current.business_object_enabled?
		return I18n.t('admin.workflow.workflow_activation_not_allowed') if subflow_nodes.present? && !Account.current.subflows_enabled?
		return I18n.t('admin.workflow.workflow_activation_with_loop_not_allowed') if Account.current.er_wf_loop_node? && loop_nodes.present? && !Account.current.loop_blocks_enabled?
		""
	end

	def edit_access_disabled?(workflow)
		Account.current.in_bo_grace_period? && workflow.nodes.readers.present?
	end

	def get_subflows_count_based_on_workspace(subflow)
		counts = Account.current.workflows.unscope(:order).where("workflow_type = #{Workflow::TYPES[:subflow]} and status != #{Workflow::STATES[:archive]}").group(:workspace_id).count
		global_workspace_count = counts[Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] || 0
		counts.delete(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
		# CASE 1: Creating subflow in Global Workspace (display_id == 1)
		# Global workspace has special logic because its subflows are shared across all workspaces
		if subflow.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
			# For global workspace, the effective count is:
			# - Global workspace count (affects all workspaces)
			# - PLUS the highest individual workspace count (worst case scenario)
			# This ensures we don't exceed the limit in any workspace when global subflows are considered
			subflows_count = (counts.values.max || 0) + global_workspace_count
		else
			# CASE 2: Creating subflow in Regular Workspace (display_id != 1)
			# For regular workspaces, the effective count is:
			# - Global workspace count (shared/inherited subflows)
			# - PLUS current workspace's own subflows
			# This ensures the combined count doesn't exceed the limit
			subflows_count = global_workspace_count + (counts[subflow.workspace_id] || 0)
		end
		subflows_count
	end

	def loop_fields_list
		case evaluate_on_loop_context
		when 'ticket'
			Workspace.current.all_ticket_fields_from_cache
		when 'problem'
			Workspace.current.all_problem_fields_from_cache
		when 'change'
			Workspace.current.all_change_fields_from_cache
		when 'release'
			Workspace.current.all_release_fields_from_cache
		when 'task'
			Task::TaskFormHelper.task_form_fields(Account.current, evaluate_on.to_sym)
		end
	end

	# Sorts workflow nodes by priority order:
	# Priority 0 (first): timer, orchestration, expression, reader, webrequest, parser
	# Priority 1 (middle): subflow, loop_block
	# Priority 2 (last): action, condition, event
	# Within each priority group, nodes are sorted by wf_node in descending order
	#
	# @param nodes_array [Array<Hash>] Array of node hashes with :wf_node key
	# @return [Array<Hash>] Sorted array of nodes
	def sort_workflow_nodes_by_priority(nodes_array)
		return nodes_array if nodes_array.blank?
		nodes_array.sort_by! do |node|
			wf_node = node[:wf_node].to_i
			priority = node_priority_for_sorting(wf_node)
			[priority, -wf_node]
		end
		nodes_array
	end

	# Determines the priority for node sorting based on wf_node value
	# Priority 0 (first): timer, orchestration, expression, reader, webrequest, parser
	# Priority 1 (middle): subflow, loop_block
	# Priority 2 (last): action, condition, event
	#
	# @param wf_node [Integer] The workflow node identifier
	# @return [Integer] Priority value (0, 1, or 2)
	def node_priority_for_sorting(wf_node)
		case
		when node_in_ranges?(wf_node, [:subflow, :loop_block])
			1
		when node_in_ranges?(wf_node, [:action, :condition, :event])
			2
		else
			0
		end
	end

	# Checks if a wf_node falls within any of the specified constant ranges
	#
	# @param wf_node [Integer] The workflow node identifier
	# @param node_types [Array<Symbol>] Array of node type symbols (e.g., [:subflow, :loop_block])
	# @return [Boolean] True if wf_node is in any of the specified ranges
	def node_in_ranges?(wf_node, node_types)
		node_types.any? { |type| wf_node.in?(Workflow::WORKFLOW_CONSTANTS[type] || []) }
	end
end
