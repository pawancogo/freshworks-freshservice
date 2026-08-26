# rubocop:disable Style/FrozenStringLiteralComment

module Workflow::ControllerMethods

	include IntegratedApplicationMethods
	include ChangeWorkflowUtilMethods
	include Workflow::FunctionalNodesUtil
	include Itil::BusinessObject::LegoUtil
	include Admin::WorkflowsHelper
  include Workflow::Constants
	include Va::Constants
	include Workflow::ReaderNodeFieldsUtil
	include Itil::RouteHelper
	include Workflow::Workload::DefaultWorkflowsConfig
  include Workflow::NodeLimitHelper
  include ApiV1V2Mappings
  include ::Itil::Evaluators::FsObjectUtil
  include Workflow::LoopNodeFieldsUtil

  SEND_APPROVAL_ACTIONS = %w[send_approval_mail request_for_approval]
  SUBFLOW_VALIDATION_ERROR = :subflow_validation_error
  META_LOOKUP_FIELDS = [:ticket, :task, :change, :asset].freeze
 # above constants will be defined - system trigger workflows

	def create
	    @workflow.name = params[:name]
	    @workflow.description = params[:description]
	    @workflow.additional_config = ( params.key?(:asset_type_id) ? {asset_type_id: params[:asset_type_id].to_i} : {} )
	    @workflow.additional_config[:task_parent_id] = params[:task_parent_id] if module_type == :task
      if params[:workflow_type].present?
        @workflow.workflow_type = params[:workflow_type].to_i
        @workflow.name = get_loop_workflow_name(@workflow.name) if @workflow.workflow_type == Workflow::TYPES[:loop_block]
      end
	    @workflow.save ? post_persist(@workflow, @workflow.updated_at) : create_error(@workflow.errors.first.message)
	end

	def update
		@workflow.name = params[:name] unless params[:name].blank?
	    @workflow.description = params[:description]
	    @workflow.additional_config[:asset_type_id] = params[:asset_type_id].to_i if params.key?(:asset_type_id)

	    @workflow.save ? post_persist(@workflow, @workflow.updated_at) : create_error(@workflow.errors)
	end

  def create_version
    check_and_create_version_for_draft
    handle_error_and_respond(@cloned_workflow)
  end

  def get_error_message
    workflows = @workflow.fetch_matched_workflow
    return "" if workflows.empty?
    return "" if workflows.first&.parent_id == @workflow.id
    i18n_key = workflows.first&.deleted ? 'already_exist_deleted' : 'already_exist'
    I18n.t("activerecord.errors.models.workflow/wf_base.attributes.name.#{i18n_key}")
  end

  def handle_error_and_respond(cloned_workflow)
    if cloned_workflow.errors.present?
      err_msg = cloned_workflow.errors.map(&:message).join(', ')
      error_hash = { status: false, message: err_msg }
      respond_to do |format|
        format.json do
          render json: error_hash, status: :bad_request
        end
      end
    else
      # Add logging to check if workflow cloned properly
      enqueue_workflow_validation(@workflow&.id, workflow: @cloned_workflow) # Validate cloned workflow structure against original
      post_persist(cloned_workflow, cloned_workflow.updated_at)
    end
	end

  def clone_workflow
    redirect_to resource_locator("admin_automators", :index) and return if !Account.current.er_subflows? && edit_access_disabled?(@workflow)

    # Add logging before clone
    Rails.logger.info "Starting workflow clone - Original: #{@workflow.id}, Account: #{Account.current.id}"

    cloned_workflow = clone_workflow_data(scoper, @workflow, nil, nil, false, false)
    # :nocov:
    if cloned_workflow.save
      enqueue_workflow_validation(@workflow.id, workflow: cloned_workflow)
      post_persist(cloned_workflow, cloned_workflow.updated_at)
    else
      create_error(cloned_workflow.errors)
    end
    # :nocov:
  end

	def create_slack_v2_workflow
		begin
	      @slack_app = current_account.installed_app_data(:slack)
	      public_channels = @slack_app.configs[:inputs]["public_channels"]
		  slack_config = get_slack_config(public_channels.blank? ? "" : public_channels.first)
		  construct_workflow slack_config
		rescue => e
		  NewRelic::Agent.notice_error(e, { description: "error while loading slack from installed app records." })
		  create_error(e.message)
	    end
	end

	def create_pagerduty_workflow
		pagerduty_config = get_pagerduty_config
		construct_workflow pagerduty_config

	end

	def create_workload_workflow
		workflow_config = default_wlm_workflow
		@workflow = scoper.build(workflow_config.slice(:name, :description))
    @composite_workflow = Workflow::ModuleFactory.get_composite_workflow(@workflow)
		workspace_id = Workspace.mode_based_workspace_id
		construct_workflow(workflow_config, workspace_id, false)
		update_wlm_config
		@json_response = ::WorkflowBlueprint.render_as_hash(@workflow, { view: :associated_skeleton, root: 'workflow'}).to_json
    render '/json_response', status: :ok
	rescue => e
		NewRelic::Agent.notice_error(e, { description: "Error while creating workload workflow." })
		create_error(e.message)
	end

	def construct_workflow(app_config, workspace_id = nil, perform_render = true)
		begin
			@workflow.status = app_config[:status]
			@workflow.module_id = app_config[:module_id]
			@workflow.additional_config = app_config[:additional_config]
			@workflow.workspace_id = workspace_id if workspace_id

			app_config[:events].each do |event|
				e = @workflow.events.build(workflow_id: @workflow.id, account_id: Account.current.id, wf_node: event[:wf_node], label: event[:label], data: event[:data], flow: event[:flow], additional_config: event[:additional_config])
				e.workspace_id = workspace_id if workspace_id
				nodes = event.delete :nodes
				nodes.each do |node|
					e.nodes.build(account_id: Account.current.id, wf_event_id: e.id, label: node[:label], wf_node: node[:wf_node], data: node[:data], additional_config: event[:additional_config], workflow_id: @workflow.id)
				end
      end
      @workflow.save!
			post_persist(@workflow, @workflow.updated_at) if perform_render
		rescue => err
			NewRelic::Agent.notice_error(err, { description: "Error while constructing workflow - AccountID::#{Account.current.id}" })
			create_error(err.message)
		end
	end

	def publish
		ActiveRecord::Base.transaction do
			if @workflow.parent_id && @workflow.draft?
				parent_workflow = scoper.find_by(id: @workflow.parent_id)
				parent_position = parent_workflow.position
				parent_api_name = parent_workflow.api_name
				parent_workflow.update({status: Workflow::STATES[:archive],
																					 position: nil,
																					 api_name: "#{parent_workflow.name}_#{Time.now.utc.to_i}",
																					 name: parent_workflow.name.concat(" - old #{Time.now.utc.to_fs(:db)}")})
				@workflow.api_name = parent_api_name
			end
			@workflow.status = Workflow::STATES[:active]
	    @workflow.position = parent_position || scoper.maximum(:position).to_i + 1
	    flash[:highlight] = "#{module_type}_workflow_#{@workflow.id}"
      @workflow.save ? post_persist(@workflow, @workflow.updated_at) : create_error(@workflow.errors.full_messages.first)
		end
	end

	def destroy
    redirect_to resource_locator("admin_automators", :index) and return if !Account.current.er_subflows? && edit_access_disabled?(@workflow)

		SidekiqWorker.enqueue(DetachWorkflow, {event_ids: @workflow.events.ids, account_id: current_account.id, module_type: module_type}) if @workflow.events.present?

		child_workflow = scoper.find_by(parent_id: @workflow.id)
		child_workflow.update_attribute(:parent_id, nil) if child_workflow

		wf_human_name = "#{human_name}-#{@workflow.name}"
		begin
			if @workflow.destroy
				flash[:notice] = t("flash.general.destroy.success", human_name: wf_human_name)
			else
				flash[:error] = t("flash.general.destroy.failure", human_name: wf_human_name)
			end
		rescue ActiveRecord::RecordNotDestroyed
			flash[:error] = t("flash.general.destroy.failure", human_name: wf_human_name)
		end
		post_persist
	end

  def set_input_data(update_data, existing_data)
    @block.input_data = [] and return if update_data.blank? && existing_data.blank?
    @block.input_data = update_data[:input_data] if update_data && update_data[:input_data]
  end

  def set_output_data(update_data, existing_data)
    @block.output_data = [] and return if update_data.blank? && existing_data.blank?
    @block.output_data = update_data[:output_data] if update_data && update_data[:output_data]
  end

  def set_loop_data(update_data, existing_data)
    return if update_data.blank? && existing_data.blank?
    @block.loop_data = update_data[:loop_data] if update_data && update_data[:loop_data]
  end

  # rubocop:disable all
  def subflow_def
    # common method for creating and updating subflow_def
    create_error(t('admin.workflow.invalid_request')) and return unless @composite_workflow.subflow? || @composite_workflow.loop_block?
    @block = @workflow.subflow_defs.find_by(wf_node: params[:wf_node]) || @workflow.subflow_defs.build({wf_node: params[:wf_node].to_i})

    update_config({ @block.wf_node => { c: params[:c], r: params[:r] }}) unless params[:r].blank? or params[:c].blank?

    data = symbolize_all_keys(ActiveSupport::JSON.decode(params[:data]), @block) if params[:data].present?
    set_input_data(data, @block.input_data)
    set_output_data(data, @block.output_data)
    set_loop_data(data, @block.loop_data)

    if @block.new_record?
      @block.flow = {}
      invalid = @workflow.subflow_defs.count >= 1 || !Workflow::SubflowDef::TYPES.value?(params[:wf_node].to_i)
    end
    begin
      ActiveRecord::Base.transaction do
        raise t('admin.workflow.invalid_request') if invalid
        @block.save!
        @workflow.save! if workflow_modified?
      end
      update_init_data_info(@block) if @block.do_until? && (@block.loop_data.dig('condition', 'data') || @block.loop_data.dig(:condition, :data))
      post_persist(@block, @workflow.updated_at)
    rescue => e
      NewRelic::Agent.notice_error(e, { description: "Error in workflow fragment creation - AccountID::#{Account.current.id}" })
      create_error(e.message)
    end
  end

  def update_init_data_info(block)
    # Handle both string and symbol keys in loop_data
    condition_data = block.loop_data.dig('condition', 'data') || block.loop_data.dig(:condition, :data)
    return if condition_data&.dig('exp') || condition_data&.dig(:exp)
    data = condition_data
    data = data.with_indifferent_access
    edit_subconditions_data(data)
    add_user_data(data) if [:ticket, :task, :change].include?(module_type)
    meta_values(data, :condition)
    add_asset_names(data)
    add_catalog_item_meta(data)
    add_workspace_meta(data) if [:ticket, :task].include?(module_type)
    add_location_and_requester_group_meta(data) if [:ticket, :task].include?(module_type)
    meta_data_lookup_fields(data, module_type) if META_LOOKUP_FIELDS.include?(module_type)
    # Update the data back to loop_data, handling both string and symbol keys
    if block.loop_data.key?('condition')
      block.loop_data['condition']['data'] = data
    elsif block.loop_data.key?(:condition)
      block.loop_data[:condition][:data] = data
    else
      # :nocov:
      Rails.logger.info "Dead code path reached"
      # :nocov:
    end
  end

	def event
    # common method for creating and updating event
    @block = @workflow.events.find_by(wf_node: params[:wf_node]) || @workflow.events.build({wf_node: params[:wf_node]})
    @block.label = params[:label] if params[:label].present?

    update_config({ @block.wf_node => { c: params[:c], r: params[:r] }}) unless params[:r].blank? or params[:c].blank?
    update_additional_config(@block) if params[:visible].present? or params[:type].present?
    @block.data = symbolize_all_keys(ActiveSupport::JSON.decode(params[:data]), @block) if params[:data].present?

    @workflow.workflow_type = @workflow.scheduled? ? @block.data.dig(:schedule_data, 'type') : nil

		if @block.new_record?
			@block.flow = {}
			@block.workspace_id = Workspace.current.display_id
			unless first_event? or prev_stage_id.blank? or prev_node_id.blank?
				@prev_stage = @workflow.events.find_by(wf_node: prev_stage_id)
				valid = insertion_valid?(@prev_stage) unless @prev_stage.blank?
				if valid
					@prev_stage.flow[prev_node_id] = @block.wf_node

					#handling event insertion in between two nodes
					unless next_node_id.blank?
						@block.flow[@block.wf_node] = ( next_node_cond.present? ? {next_node_cond => next_node_id} : next_node_id )
						next_nodes = next_nodes_until_block(@prev_stage, next_node_id)
						next_nodes.each do |node|
							n = @prev_stage.flow.delete(node)
              @block.flow[node] = n if n.present?
						end
					end
					prev_stage_changed = true
				end
			end
		end

		begin
		  raise t('admin.workflow.invalid_request') if valid == false || (Account.current.er_subflows? && @composite_workflow.subflow?) || (Account.current.er_wf_loop_node? && @composite_workflow.loop_block?)
      raise t('js_translations.wf_schedule_event.schedule_time_invalid') if Account.current.er_subflows? && invalid_event_configuration?(@block, @workflow)
          ActiveRecord::Base.transaction do
            @prev_stage.save! if prev_stage_changed
            Workflow::ScheduleData.new(@block.data[:schedule_data]) if @workflow.scheduled?
            @block.save!
            update_nodes_with_event_id(@prev_stage.nodes.where(wf_node: next_nodes), @block.id, :event) if next_nodes.present? # for event insertion in between
            update_config(symbolize_hash(params[:m_nodes])) if params[:m_nodes].present? and prev_stage_changed
			      @workflow.save! if workflow_modified?
            post_persist(@block, @workflow.updated_at)
          end
        rescue => e
          	NewRelic::Agent.notice_error(e, { description: "Error in workflow event creation - AccountID::#{Account.current.id}" })
          	create_error(e.message)
        end
  end

  def update_loop_block_node_label
    return unless @workflow.loop_block?
    create_error(t('flash.workflow.loop_update_disabled'), 'loop_update_disabled') and return unless current_account.loop_blocks_feature?
    node = Workflow::WorkflowNodeMapping.find_by(subflow_id: @workflow.id).node
    return unless node
    node.instance_variable_set(:@updated_description, params[:description]) if params[:description] != @workflow.description
    node.update!(label: params[:node_label])
  end

  def node
    # common method for creating and updating action/condition/reader/orch/parser/webrequest node
	  update_time_to_utc(params) if node_type(params[:wf_node]) == :reader
    @node = @block.nodes.find_by(wf_node: params[:wf_node]) || @block.nodes.build({ wf_node: params[:wf_node], workflow_id: @workflow.id })
    @node.build_node_mapping(subflow_id: params[:subflow_id]) if should_build_node_mapping?
    @node.label = params[:label] unless params[:label].blank?
    update_config({ @node.wf_node => { c: params[:c], r: params[:r] }}) unless params[:r].blank? or params[:c].blank?
    @node.data = symbolize_all_keys(ActiveSupport::JSON.decode(params[:data]), @node) unless params[:data].blank?
    sanitize_approval_info if Account.current.parallel_approvals? || Account.current.er_wf_approval_group_ui_migration?
    @node.instance_variable_set(:@generated_parser_output, params['is_output_updated'].to_bool) if node_type(wf_node).eql?(:parser) && params['is_output_updated']
    if params[:type].present?
      update_additional_config(@node)
    else
      @node.additional_config = nil if @node.additional_config.present? && @node.additional_config[:type].present? && !params[:type].present?
    end
    next_event = nil
    if @node.new_record?
      valid = insertion_valid?(@block)
      if valid
        modify_stage_flow
        event_changed = true
      end
    else
      next_event = update_proceed_when
    end
    begin
      raise t('admin.workflow.invalid_request') if valid == false
      valid_v1_node = v1_deprecated?

      ActiveRecord::Base.transaction do
        @block.save! if event_changed
        @node.save!
        next_event.save! if next_event.present? && next_event.approval_event?
        update_config(symbolize_hash(params[:m_nodes])) if params[:m_nodes].present? and event_changed
        update_has_v1_workflow if valid_v1_node
        @workflow.save! if workflow_modified?
        process_webhook_secrets(@node.data) if Account.current.er_wf_orc_cred_fields? && node_type(params[:wf_node]) == :action
        process_orchestration_secrets(@node.data) if Account.current.er_wf_orc_cred_fields? && node_type(params[:wf_node]) == :orchestration
        post_persist(@node, @workflow.updated_at)
      end
    rescue WorkflowNodes::Errors::InvalidDataError => record_invalid_error
      render_validation_error(record_invalid_error.errors)
      NewRelic::Agent.notice_error(record_invalid_error, { description: "[INVALID_NODE_DATA] - AccountID::#{Account.current.id} NODE_ID: #{@node.id}" })
      return
    rescue => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Node::NodeCreationError.new("Error in workflow node creation - | act_em: - #{e.message} | act_ec: - #{e.class}"))
      create_error(e.message)
    end
  end
  # rubocop:enable all

  def sanitize_approval_info
    return unless @node.data[:actions].to_s.include?('request_for_approval')

    @node.data[:actions].each_with_index do |acn, i|
      next unless acn[:name].eql?('request_for_approval')
      @node.data[:actions][i] = acn[:group].map(&:deep_symbolize_keys!)
      @node.data[:actions] << { name: 'approval_chain_rule', value: acn[:approval_chain_rule] } if acn[:approval_chain_rule]
      @node.data[:proceed_when] = acn[:proceed_when]
      break
    end
    @node.data[:actions].flatten!
  end

  def render_validation_error(errors)
    @response_data = { error: 'Node validation failed', message: errors }
    render '/response', status: :bad_request
  end

	def node_info
    node_type = get_wf_node_type(params[:wf_node].to_i)
    if [:event, :subflow_def, :loop_block].include?(node_type)
      @item = load_block
      @item = enrich_note_event(@item, current_account) if node_type == :event && module_type == :change && !@workflow.scheduled?
      add_dependent_data_to_subflow_defs(@item.output_data) if @item.respond_to?(:output_data) && @item.output_data.present?
    else
      @item = load_node
      update_to_account_time(@item.data[:all]) if node_type == :reader && @item.data[:evaluate_type].eql?("custom_objects")
	    convert_uuid_to_emails(@item.data) if current_account.fr_pm_enabled?
      edit_subconditions_data(@item.data) if node_type == :condition && !cond_expression
      edit_nested_fields_data(@item.data) if node_type == :action
      format_task_custom_fields(@item.data) if node_type == :action
      add_user_data(@item.data) if node_type == :condition and [:ticket, :task, :change].include?(module_type) && !cond_expression
      meta_values(@item.data, node_type) if node_type == :reader || (node_type == :condition && !cond_expression)
      sr_meta_values(@item.data) if node_type == :reader && %i(ticket task).include?(module_type)
      add_approver_data(@item.data) if node_type == :action and [:ticket, :change, :asset, :task].include?(module_type)
      mask_auth_values( @item.data) if node_type == :webrequest
      process_orchestration_secrets(@item.data) if Account.current.er_wf_orc_cred_fields? && node_type == :orchestration
      add_workspace_meta(@item.data) if node_type == :condition && !cond_expression && [:ticket, :task].include?(module_type)
      add_location_and_requester_group_meta(@item.data) if node_type == :condition && !cond_expression && [:ticket, :task].include?(module_type)
      add_catalog_item_meta(@item.data)
      add_lookup_names(@item.data) if node_type == :condition && module_type == :application_user
      actionable_lookup_details(@item.data) if node_type == :action && [:ticket, :task, :change].include?(module_type)
      Account.current.itam_powered_from_device42? ? add_itam_entity_names(@item.data) : add_asset_names(@item.data)
	  	check_credential_node(@item.data, node_type) if node_type == :action || node_type == :webrequest
      node_type == :action && %i(ticket change).include?(module_type) && add_set_requester_action_metadata(@item.data)
      add_a_cc_action_metadata(@item.data, node_type)
      if module_type == :asset # for user name to be displayed in automator show page
        data = @item.data[:actions] || @item.data[:any] || @item.data[:all]
        add_user_names(data) if data.present? && data.detect { |datum| datum[:name] == "user_id" }
      end
      @item = enrich_note_action(@item, current_account) if module_type == :change && node_type == :action
      # :nocov:
      unless Account.current.old_sandbox?
        @item.data[:has_edit_access] = User.current.privilege?(:manage_restricted_field_group_placeholders) ? true : extract_restricted_field_group_placeholders(@item.data.to_json).blank?
      end
      # :nocov:
    end
    add_dependent_data_to_workflow_node(@item) if [:subflow].include?(node_type) && @item.respond_to?(:data) && @item.data.present? && @item.data.dig(:mappings).present?
    add_department_names(@item.data) unless block_node_type?(node_type)
    meta_data_lookup_fields(@item.data, module_type) if META_LOOKUP_FIELDS.include?(module_type) && %I(event condition action).include?(node_type)
		process_webhook_secrets(@item.data) if Account.current.er_wf_orc_cred_fields? && node_type == :action
    group_approval_data(@item.data) if Account.current.parallel_approvals? && !block_node_type?(node_type)
    add_loop_meta_infos(@item.data) if Account.current.er_wf_loop_node? && node_type == :condition && !cond_expression
    add_document_template_fields(@item.data, node_type) if Account.current.esm_doc_list_view? && node_type == :action && %i(ticket task change).include?(module_type)
		post_persist(@item)
	end

  def add_loop_meta_infos(data)
    data.first[1].each do |item|
      next unless item[:module].present? && item[:parent_type] == 'loop_block'
      add_sr_loop_data(item) if item[:module] == 'service_catalog'
      meta_data_lookup_fields(@item.data, item[:module].to_sym) if META_LOOKUP_FIELDS.include?(item[:module].to_sym)
    end
  end

  def add_sr_loop_data(item)
    catalog_items = Workspace.current.catalog_items.where("id IN (?)", item[:item_id])
    subconditions = Catalog::Item.custom_fields_with_date(current_account, catalog_items.ids)
    catalog_items.each do |catalog_item|
      sr_lookup_meta_data([item], subconditions[catalog_item.id.to_s], catalog_item)
    end
  end

  def add_set_requester_action_metadata(action_data)
    tmp = %i(readers lookup_data sr_lookup_fields)
    acts = %w(set_requester set_request_for)
    su = Account.current.system_user_from_cache
    action_data[:actions].each do |action|
      c = acts.include?(action[:name]) && tmp.none? { |k| action.key?(k) }
      c && begin
        if action[:value].to_s == su.try(:id).to_s
          action[:init_data] = presentable_data([su], {include_workspace_data: fetch_config('workspace_data')}, :all_users).values
        else
          user_data(action)
        end
      end
    end
  end

  def add_a_cc_action_metadata(action_data, node_type)
    return unless node_type == :action && (module_type == :ticket || action_data[:target].eql?('parent_ticket')) && Account.current.er_wf_cc_to?
    action_data[:actions].each do |action|
      add_a_cc_data(action) if action[:name] == 'add_a_cc'
    end
  end

  def group_approval_data(data)
    return unless data.to_s.include?('send_approval_mail')

    grouped_actions = []
    result_actions = []
    last_index = nil
    count = 0
    approval_chain_rule = nil

    actions = data[:actions]
    actions.each_with_index do |action, index|
      if action[:name] == 'send_approval_mail'
        grouped_actions << action
        last_index = index
        count = count + 1
      elsif action[:name] == 'approval_chain_rule'
      	approval_chain_rule = action[:value]
      else
        result_actions << action
      end
    end

    grouped_action = {
      'name' => 'request_for_approval',
      'group' => grouped_actions,
      'proceed_when' => data.delete(:proceed_when)
    }
    grouped_action['approval_chain_rule'] = approval_chain_rule if approval_chain_rule

    result_actions.insert(last_index - (count - 1), grouped_action)
    data[:actions] = result_actions
  end

  def process_orchestration_secrets(data)
    # masking the password(auth_value) field for inline credentials in the workflow for orchestration/app node(ssh_orch and powershell).
    params = data&.dig(:params)
    app_name = data&.dig(:app_name)
    return unless Va::OrchestrationConstants::ORCH_FLOW_APP_PWDS.key?(app_name)
    params&.with_indifferent_access.each do |key, _value|
      params[key] = ''  if Va::OrchestrationConstants::ORCH_FLOW_APP_PWDS[app_name].include?(key.to_s)
    end
  end

  def process_webhook_secrets(filter_data)
    filter_data[:actions].collect do  |data|
      data[:api_key] = '' if Account.current.er_wf_orc_cred_fields? && data[:name].to_sym == :trigger_webhook && data.dig(:api_key)
    end
  end

  def delete_event
    # cannot delete first event
    if prev_stage_id.present?
      @prev_stage = @workflow.events.find_by(wf_node: prev_stage_id)
      valid = deletion_valid?(@prev_stage, @block.wf_node) if @prev_stage.present?
      if valid # merge two flows
        if branch.present?
          target_node = @block.flow[@block.wf_node][branch.to_i]
          next_nodes = next_nodes_until_block(@block, target_node)
          next_nodes.each do |node|
            n = @block.flow.delete(node)
            @prev_stage.flow.merge!({ node => n}) unless n.blank?
          end
        else
          @prev_stage.flow.merge!(@block.flow)
          target_node = @prev_stage.flow[@block.wf_node]
          next_nodes = @block.nodes.select(:wf_node).map(&:wf_node)
          @prev_stage.flow.delete @block.wf_node
        end
        modify_delete_flow(@prev_stage, target_node)
        prev_stage_changed = true
      end
    end
    begin
      raise t('admin.workflow.invalid_request') if valid == false
      ActiveRecord::Base.transaction do
      	update_nodes_with_event_id(@block.nodes.where(wf_node: next_nodes), @prev_stage.id, :event) if prev_stage_changed and next_nodes.present?
        @block.nodes.select(:wf_node).each { |node| delete_config(node.wf_node) } # to handle deletion of branch for special events
        delete_config(@block.wf_node)
				@block.audit_prev_node_id = params.dig(:prev_node, :id)
				@block.instance_variable_set(:@audit_linked_to, params.dig(:prev_node, :condition))
				@block.destroy
        @prev_stage.save! if prev_stage_changed
        bulk_delete_events(params[:d_events]) unless params[:d_events].blank?
        update_config(symbolize_hash(params[:m_nodes])) if params[:m_nodes].present? and prev_stage_changed
        @workflow.save!
        post_persist(nil, @workflow.updated_at)
      end
    rescue => e
      NewRelic::Agent.notice_error(e, { description: "Error in workflow event deletion - AccountID::#{Account.current.id}" })
      create_error(e.message)
    end
  end

  def delete_node
    wf_node = @node.wf_node
    node_type = node_type(wf_node)
    valid = deletion_valid?(@block, wf_node)
    if params[:toggle] # delete YES branch
      toggle_no = 0
      toggle_yes = 1
    else # delete NO branch
      toggle_no = 1
      toggle_yes = 0
    end
    if valid
      if NON_BRANCHING_NODES.include?(node_type) || ((CON_ORC_WEB_NODES.include?(node_type)) && !@block.flow[wf_node].is_a?(Hash))
        target_node = @block.flow[wf_node]
        target_node = nil if node_type(target_node) == :event and @composite_workflow.find_block(target_node).invisible?
      else
        target_node = @block.flow[wf_node][toggle_no]
        f_node_d = @block.flow[wf_node][toggle_yes]
				@node.instance_variable_set(:@audit_deleted_branch, toggle_yes) if node_type == :condition && f_node_d
        # delete the else branch if a condition is deleted
        unless f_node_d.blank?
          next_nodes = next_nodes_until_block(@block, f_node_d)
          next_nodes.each do |node|
            @block.flow.delete(node)
            delete_config(node)
          end
        end
      end
      @block.flow.delete wf_node
      modify_delete_flow(@block, target_node)
    end
    begin
      raise t('admin.workflow.invalid_request') if valid == false
      ActiveRecord::Base.transaction do
        @block.save!
        Rails.logger.info "nodes to be deleted are found in the flow #{next_nodes} for event #{@block.id} & workflow #{@workflow.id} - account #{Account.current.id}" if next_nodes.present? && next_nodes.any? { |node| @block.flow.key?(node) }
        @block.nodes.where(wf_node: next_nodes).destroy_all if next_nodes.present?
        # destroy all events in else block
        bulk_delete_events(params[:d_events]) unless params[:d_events].blank?
        Rails.logger.info "nodes to be deleted are found in the flow #{wf_node} for event #{@block.id} & workflow #{@workflow.id} - account #{Account.current.id}" if @block.flow.key?(wf_node)
        @node.destroy
        delete_config(wf_node)
        update_config(symbolize_hash(params[:m_nodes])) if params[:m_nodes].present?
        update_has_v1_workflow  if Account.current.api_v1_deprecated_wf_feature? && [:action, :webrequest, :condition].include?(node_type)
        @workflow.save!
        post_persist(nil, @workflow.updated_at)
      end
    rescue => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Node::NodeDeletionError.new("Error in workflow node deletion - | act_em: - #{e.message} | act_ec: - #{e.class}"))
      create_error(e.message)
    end
  end

  def create_special_node
    hidden_block = @workflow.events.build({ wf_node: params[:hidden_stage][:wf_node].to_i, label: params[:hidden_stage][:label] })
    hidden_block.data = symbolize_all_keys(ActiveSupport::JSON.decode(params[:hidden_stage][:data]), hidden_block)
    hidden_block.additional_config = { visible: 0, type: Workflow::WfBase::SPECIAL_NODE_TYPES_BY_VALUE[params[:hidden_stage][:node_type]] }
    @node = params[:hidden_stage][:flow].eql?("next".freeze) ? @block.nodes.build({ wf_node: params[:wf_node], workflow_id: @workflow.id }) : hidden_block.nodes.build({ wf_node: params[:wf_node], workflow_id: @workflow.id })
    @node.build_node_mapping(subflow_id: params[:subflow_id]) if should_build_node_mapping?
    @node.label = params[:label]
    update_config({ @node.wf_node => { c: params[:c], r: params[:r] }})
    @node.data = symbolize_all_keys(ActiveSupport::JSON.decode(params[:data]), @node) unless params[:data].blank?
    @node.additional_config = { type: type } unless params[:type].blank?
    sanitize_approval_info if Account.current.parallel_approvals? || Account.current.er_wf_approval_group_ui_migration?
    set_proceed_when(params[:hidden_stage][:node_type], params[:hidden_stage][:flow], hidden_block)
    if params[:hidden_stage][:flow].eql?("next".freeze) # set type for approval action
      if prev_node_cond.blank?
        @block.flow[prev_node_id] = @node.wf_node
      else
        @block.flow[prev_node_id][prev_node_cond] = @node.wf_node
      end
      @block.flow[@node.wf_node] = hidden_block.wf_node
      if params.dig(:hidden_stage, :node_type) && Workflow::WorkflowNode::HIDDEN_EVENT_NODES.include?(params.dig(:hidden_stage, :node_type).to_sym)
        hidden_block.flow = { hidden_block.wf_node => next_node_id }
      else
        hidden_block.flow = { hidden_block.wf_node => { params[:hidden_stage][:cond].to_i => next_node_id }}
      end
      next_nodes = next_nodes_until_block(@block, next_node_id)
      next_nodes.each do |node|
        n = @block.flow.delete(node)
        hidden_block.flow[node] = n if n.present?
      end
    else
      @block.flow[prev_node_id] = hidden_block.wf_node
      if params.dig(:hidden_stage, :node_type) && Workflow::WorkflowNode::HIDDEN_EVENT_NODES.include?(params.dig(:hidden_stage, :node_type).to_sym)
        hidden_block.flow = { hidden_block.wf_node => @node.wf_node }
      else
        hidden_block.flow = { hidden_block.wf_node => { params[:hidden_stage][:cond].to_i => @node.wf_node }}
      end
      hidden_block.flow[@node.wf_node] = next_node_id if next_node_id.present?
    end
    begin
      valid_v1_node = v1_deprecated?

      ActiveRecord::Base.transaction do
        hidden_block.save!
        @node.save!
        @block.save!
        update_nodes_with_event_id(@block.nodes.where(wf_node: next_nodes), hidden_block.id, :event) if next_nodes.present?
        update_config(symbolize_hash(params[:m_nodes])) if params[:m_nodes].present?
        update_has_v1_workflow if valid_v1_node
        @workflow.save!
        post_persist(@node, @workflow.updated_at)
      end
    rescue => e
      error = Workflow::Exceptions::Node::NodeCreationError.new("Error in workflow special node creation - | act_em: - #{e.message} | act_ec: - #{e.class}")
      error.set_backtrace(e.backtrace)
      NewRelic::Agent.notice_error(error)
      Rails.logger.info("Error in workflow special node creation - AccountID::#{Account.current.id}")
      create_error(e.message)
    end
  end

  def delete_special_node
    begin
      ActiveRecord::Base.transaction do
        hidden_block = @workflow.events.find_by(wf_node: params[:hidden_stage][:wf_node].to_i)
        if params[:hidden_stage][:flow].eql?("next".freeze)
          @node = @block.nodes.find_by(wf_node: params[:wf_node].to_i)
          if node_type(params[:wf_node]) == :action
            toggle_cond = params[:toggle] ? REJECTED : APPROVED
						@node.instance_variable_set(:@audit_deleted_branch, params[:toggle] ? APPROVED : REJECTED) if hidden_block.flow[hidden_block.wf_node]&.length > 1
          end
          target_node = toggle_cond.present? ? hidden_block.flow[hidden_block.wf_node][toggle_cond] : hidden_block.flow[hidden_block.wf_node]
          next_nodes = next_nodes_until_block(hidden_block, target_node) if target_node.present?
          if next_nodes.present?
            next_nodes.each do |node|
              n = hidden_block.flow.delete(node)
              @block.flow[node] = n if n.present?
            end
            update_nodes_with_event_id(hidden_block.nodes.where(wf_node: next_nodes), @block.id, get_wf_node_type(params[:stage_id].to_i))
          end
          hidden_block.nodes.select(:wf_node).each { |node| delete_config(node.wf_node) } # to handle deletion of branch for special events
          @block.flow.delete @node.wf_node
          modify_delete_flow(@block, target_node)
        else
					# for handling leaf node deletion
					if !node_type(params[:wf_node]).eql?(:event)
						@node = hidden_block.nodes.find_by(wf_node: params[:wf_node].to_i)
						@node.instance_variable_set(:@audit_node_delete, true)
					else
						@node = @composite_workflow.find_block(params[:wf_node].to_i)
						@node.audit_prev_node_id = params.dig(:prev_node, :id)
						@node.instance_variable_set(:@audit_linked_to, hidden_block.flow[hidden_block.wf_node].keys.first)
					end
					hidden_block.audit_prev_node_id = params.dig(:prev_node, :id)
          # flow wont get merged as this is for leaf node
          target_node = hidden_block.flow[params[:wf_node].to_i]
          # this is to handle inverted L shape condition and approval action leaf nodes where no / reject branch gets deleted
          if node_type(params[:wf_node]) == :condition and !target_node.blank?
            target_node = target_node[FALSE]
            next_nodes = next_nodes_until_block(hidden_block, target_node) if target_node.present?
            next_nodes.each { |node| delete_config(node) }
          end
          target_node = nil
          modify_delete_flow(@block, target_node)
        end
        @block.save!
        delete_config(@node.wf_node)
        @node.destroy
        hidden_block.destroy
        bulk_delete_events(params[:d_events]) unless params[:d_events].blank?
        update_config(symbolize_hash(params[:m_nodes])) if params[:m_nodes].present?
        update_has_v1_workflow  if Account.current.api_v1_deprecated_wf_feature? && [:action, :webrequest, :condition].include?(node_type(params[:wf_node]))
        @workflow.save!
        # Queue background validation for special node deletion
        post_persist(nil, @workflow.updated_at)
      end
    rescue => e
      NewRelic::Agent.notice_error(Workflow::Exceptions::Node::NodeDeletionError.new("Error in workflow special node deletion - | act_em: - #{e.message} | act_ec: - #{e.class}"))
      Rails.logger.info("Error in workflow special node deletion - AccountID::#{Account.current.id}")
      create_error(e.message)
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity

  def check_name
  	all_workflows = Workspace.current.global_workspace? ? Account.current.all_workflows.safe_send(module_scope_name) : scoper
    workflow = all_workflows.find_by(name: params[:q])
    workflow.present? ? post_persist(workflow) : create_error
	end

	def update_nodes_with_event_id(nodes, event_id, changing_node_type)
    if [:subflow_def, :do_while_loop, :for_loop].include?(changing_node_type)
      Account.current.is_sandbox? ? nodes.each { |node| node.subflow_def_id = event_id; node.wf_event_id = nil; node.save! } : nodes.update_all(subflow_def_id: event_id, wf_event_id: nil)
    else
      Account.current.is_sandbox? ? nodes.each { |node| node.wf_event_id = event_id; node.subflow_def_id = nil; node.save! } : nodes.update_all(wf_event_id: event_id, subflow_def_id: nil)
    end
  end

  def fetch_mod_custom_fields
    if params[:mod].eql?('catalog_item'.freeze)
      data = catalog_item_custom_fields.select { |d| d[:field_type] != Catalog::ItemConstants::CUSTOM_STATIC_RICH_TEXT }
      res = ActiveSupport::JSON.encode(data)
    end
    render json: res
  end

	def toggle_condition
		wf_node = params[:wf_node].to_i
		if @block.flow[wf_node].present? and @block.flow[wf_node].is_a?(Hash)
			temp = @block.flow[wf_node][TRUE]
			@block.flow[wf_node][TRUE] = @block.flow[wf_node][FALSE]
			@block.flow[wf_node][FALSE] = temp
			@block.save ? post_persist(nil, @workflow.updated_at) : create_error
		else
			create_error
		end
	end

  def nodes_data
    if !Account.current.er_wf_loop_node?
      result = reader_fields_data
    elsif params[:subflow_fields].present?
      result = subflow_input_output_fields_data(params[:subflow_fields])
    elsif node_type(params[:wf_node].to_i) == :loop_block
      result = loop_fields_data
    else
      result = reader_fields_data
    end
    render json: result
  end

  def journey_metadata
    # Handler for placeholders fetch
    if params.dig(:journey_id).present? && params.dig(:activity_id).present?
      result = JourneyService::Utils.placeholder_meta(params[:journey_id], params[:activity_id], params[:page])
    # Handler for activity meta fetch
    elsif params.dig(:journey_id).present?
      result = JourneyService::Utils.activity_meta(params[:journey_id], params[:page])
    # Handler for journey meta fetch
    else
      result = JourneyService::Utils.journey_meta(params[:search_term], params[:page])
    end
    render json: { meta_data: result }
  rescue => e
    NewRelic::Agent.notice_error(e, { description: "Error in journey metadata fetch - AccountID::#{Account.current.id}" })
    render json: { meta_data: [] }
  end

  def loop_fields_data
    result = { 'loop' => [] }
    loop_data = loop_node_data&.loop_data
    return result unless loop_data

    loop_data.symbolize_keys!
    fields = get_loop_block_placeholder(loop_data)
    node_data = build_node_data(@node, :loop_block)
    node_data[:fields] = fields
    result['loop'] << node_data
    result
  end

  def get_loop_block_placeholder(loop_data = nil)
    placeholders = fetch_placeholders_by_type(loop_data) || []
    placeholders << { placeholder_name: 'counter', placeholder_value:  I18n.t('js_translations.workflow_lookup.loop_placeholder.counter_label') }
    placeholders
  end

  def fetch_placeholders_by_type(loop_data)
    module_type = loop_data[:evaluate_on]
    parent_type = loop_data[:parent_type]&.to_sym
    name = loop_data[:name]

    case parent_type
    when :reader
      get_reader_data(loop_data)
    when :parser
      get_parser_data
    when :ticket_fields, :change_fields
      get_multiselect_fields(module_type.to_sym, name)
    when :sr_lookup_fields
      get_sr_fields(module_type.to_sym, loop_data[:field_id], loop_data[:item_id])
    else
      handle_associated_entities(module_type.to_sym, name)
    end
  end

  def handle_associated_entities(module_type, name)
    return [] unless name && associated_entities[module_type]&.key?(name.to_sym)
    get_associated_entity_fields(module_type, name)
  end

  def get_associated_entity_fields(module_type, name)
    case name
    when 'itil_tasks'
      tcpr_placeholder_and_condition_fields(:task, module_type)
    when 'tickets', 'tickets_caused', 'minor_tickets', 'successor_tickets'
      tcpr_placeholder_and_condition_fields(:ticket, module_type)
    when 'itil_changes', 'itil_change_causes'
      tcpr_placeholder_and_condition_fields(:change, module_type)
    when 'itil_problems'
      tcpr_placeholder_and_condition_fields(:problem, module_type)
    when 'config_items'
      get_asset_fields(:asset)
    else
      []
    end
  end

  def get_reader_data(loop_data)
    result = {}
    memoized_fields ||= {}
    reader_node = @workflow.nodes.find_by(wf_node: loop_data[:parent_value])
    return unless reader_node
    node_type = node_type(reader_node.wf_node)
    return unless node_type.in?(FUNCTIONAL_NODE_TYPE)
    update_to_account_time(reader_node.data[:all]) if node_type == :reader && reader_node.data[:evaluate_type].eql?("custom_objects")
    process_reader_node(reader_node, node_type, result, memoized_fields)
    return if result['readers'].blank?
    fields = result['readers'].first[:fields]
    fields.each { |field| field[:operator_type] = 'loop_block' }
    fields
  end

  def loop_node_data
    node = load_node
    loop_wf = Account.current.workflows.find_by(id: node.node_mapping.subflow_id)
    return nil unless loop_wf
    loop_wf.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:for_loop])
  end

  def subflow_input_output_fields_data(io_param)
    result = {}
    subflow_def = @workflow.subflow_defs.find_by(wf_node: Workflow::SubflowDef::TYPES[:subflow])
    return result if subflow_def.blank?
    subflow_data = (io_param.to_sym == :input) ? subflow_def.input_data : subflow_def.output_data
    subflow_data.each do |input|
      input = input.with_indifferent_access
      next unless input[:type].to_s.eql?(Workflow::SubflowDef::DATA_TYPES[:fs_object].to_s)
      object_type = input.dig(:fs_object, :name)
      result[input[:key]] = process_subflow_field(input, object_type)
    rescue => e
      NewRelic::Agent.notice_error(e, { description: "Error in subflow input/output fields data fetch - AccountID::#{Account.current.id}" })
      Rails.logger.error("Error in subflow input/output fields data fetch - AccountID::#{Account.current.id} - #{e.message}")
      e.backtrace.each { |line| Rails.logger.error(line) }
      result[input[:key]] = []
    end
    result
  end

  def process_subflow_field(input, object_type)
    case object_type.to_sym
    when :ticket_fields, :problem_fields, :change_fields, :release_fields
      process_tcpr_field(input, object_type)
    when :task_fields
      process_task_field(input)
    when :custom_objects
      process_custom_object_field(input)
    else
      process_standard_object_field(input, object_type)
    end
  end

  def process_tcpr_field(input, object_type)
    return [] unless valid_tcpr_input?(input)
    scoper = get_scoper
    object_name = extract_object_name(input)
    return [] if object_name.nil?
    cached_field = find_cached_field(scoper, object_type, object_name)
    return [] if cached_field.blank?
    safe_send(:tcpr_fields, cached_field, input, object_type)
  end

  def valid_tcpr_input?(input)
    input.present? && input[:fs_object].present?
  end

  def get_scoper
    Workspace.current.presence ? Workspace.current : Account.current
  end

  def extract_object_name(input)
    input.dig(:fs_object).dig(:value)
  end

  def find_cached_field(scoper, object_type, object_name)
    fields_collection = scoper&.send("#{object_type}")
    return nil if fields_collection.nil?
    fields_collection.find_by(name: object_name.to_sym)
  end

  def process_task_field(input)
    return [] unless valid_tcpr_input?(input)
    object_name = extract_object_name(input)
    return [] if object_name.nil?
    cached_field = Account.current.task_fields_from_cache(task_parent_entity.to_sym).find { |tf| tf.name.to_s == object_name.to_s }
    return [] if cached_field.blank?
    safe_send(:list_task_fields, cached_field, input)
  end

  def process_custom_object_field(input)
    return [] if input.nil? || input[:fs_object].nil?
    object_id = input.dig(:fs_object).dig(:value)
    return [] if object_id.nil?
    reader_fields(object_id.to_i, true, input)
  end

  def process_standard_object_field(input, object_type)
    scoper = Workspace.current.presence ? Workspace.current : Account.current
    safe_send("standard_object_fields", input, object_type, scoper)
  end

  def reader_fields_data
    result = {}
    memoized_fields ||= {}
    @workflow.nodes.readers.find_each(batch_size: 300) do |node|
      node_type = node_type(node.wf_node)
      next unless node_type.in?(FUNCTIONAL_NODE_TYPE)
      update_to_account_time(node.data[:all]) if node_type == :reader && node.data[:evaluate_type].eql?("custom_objects")
      process_reader_node(node, node_type, result, memoized_fields)
    end
    result['readers'] = result['readers'].sort_by { |rec| rec[:node_id] } if result['readers'].present?
    result
  end

  private

  def process_reader_node(node, node_type, result, memoized_fields)
    node_data = build_node_data(node, node_type)
    type = node_type.to_s.pluralize
    result[type] ||= []
    bo_id = node.data[:evaluate_on]
    cache_key = "#{node_type}_fields_#{bo_id}"
    memoized_fields[cache_key] ||= safe_send("#{node_type}_fields", bo_id)
    node_data[:fields], record_not_found = memoized_fields[cache_key]
    result[type] << node_data unless record_not_found
  end

  def build_node_data(node, node_type)
    label_id = node_label_id(node.data[:label_id], node_type)
    {
      id: label_id,
      node_id: node.wf_node,
      label: label_id.dup.concat(' - ').concat(node[:label])
    }
  end

  # for configuring new v1 endpoints add it in a reverse order in FS_V1_URL
  def suggested_v2_url(url)
    return nil if url.blank? || url.match?(V2_API_REGEX)
    v1_url = FS_V1_URL.keys.find { |key| url.match?(key) }
    return nil unless v1_url
    cname = !url.match?(FS_DOMAIN_REGEX)
    domain = get_domain_for_v2_url(url, cname)
    v2_url = domain.present? ? 'https://' + domain + FS_V1_URL[v1_url] : FS_V1_URL[v1_url]
    { v2_url: v2_url, cname: cname, is_path: domain.blank? }
  end

  def parse_sort_order_param(sort_order, default_sort_order = Workflow::Constants::SORT_ORDER.last)
    Workflow::Constants::SORT_ORDER.include?(sort_order) && sort_order || default_sort_order
  end

  def parse_sort_by_param(allowed_columns, sort_by_column)
    allowed_columns.include?(sort_by_column) ? sort_by_column : allowed_columns.last
  end

  def get_domain_for_v2_url(url, cname)
    uri = url.split(Regexp.union(%w[:// /]))
    uri = uri[0].include?('http') ? uri[1] : uri[0]
    return uri unless cname
    BaseRedis.get_value_from_hash_key(Redis::RedisKeys::API_V1_CNAME_ACCOUNTS_HASH % { account_id: Account.current.id }, uri)
  end

  def update_workflow_v1_redis_keys(v1_url_flag, workflow_id)
    redis_key = Redis::RedisKeys::API_V1_WF_IDS % { account_id: Account.current.id }
    if v1_url_flag
      BaseRedis.sadd(redis_key, workflow_id) if BaseRedis.smembers(redis_key).count < 20
    else
      BaseRedis.srem(redis_key, workflow_id)
    end
  end

  def update_has_v1_workflow
    node_types_to_query = [Workflow::WORKFLOW_CONSTANTS[:action], Workflow::WORKFLOW_CONSTANTS[:webrequest]]
    has_v1_url = !!@workflow.nodes.where(wf_node: node_types_to_query).find { |node| node.additional_config.present? && node.additional_config[:has_v1_api].present? }
    update_has_v1_flag(has_v1_url, @workflow)
    update_workflow_v1_redis_keys(has_v1_url, @workflow.id)
  end

  def update_has_v1_flag(v1_url_flag, obj_to_update)
    if v1_url_flag
      additional_config = obj_to_update.additional_config || {}
      additional_config.merge!({ has_v1_api: true })
      obj_to_update.additional_config = additional_config
    else
      obj_to_update.additional_config.delete(:has_v1_api) if obj_to_update.additional_config&.dig(:has_v1_api).present?
    end
  end

  def api_validation_response(data, status)
    respond_to do |format|
      format.json { render json: data.as_json, status: status }
    end
  end

  def actions_v1_check(actions)
    actions.each_with_object([]) do |action, urls|
      if action[:name].present? && action[:name].eql?(V1_DEPRECATED_NODE_LABELS[:trigger_webhook])
        recomended_url = suggested_v2_url(action[:url])
        urls << {id: action[:id].presence, v1_url: action[:url]}.merge(recomended_url) if recomended_url
      end
    end
  end

  def webrequest_v1_check(url)
    recomended_url, webrequest_data = suggested_v2_url(url), []
    webrequest_data << {id: -1, v1_url: url}.merge(recomended_url) if recomended_url
    webrequest_data
  end

  def check_v1_v2
    valid_urls, data = [], params[:data]
    data = ActionController::Parameters.new(JSON.parse(data)) if data.is_a?(String)
    if data[:actions].present?
      valid_urls = actions_v1_check(data[:actions])
    elsif params[:type].present? && params[:type].eql?(V1_DEPRECATED_NODE_LABELS[:webrequest])
      valid_urls = webrequest_v1_check(data[:url])
    end
    valid_urls
  end

  def v1_deprecated?
    valid_v1_node = Account.current.api_v1_deprecated_wf_feature? && [:action, :webrequest].include?(node_type(params[:wf_node]))
    # we will be validating the v1_url flag in model level in future if it is required
    v1_urls = (valid_v1_node && params[:data].present?) ? check_v1_v2 : []
    raise t('admin.workflow.invalid_request') if v1_urls.present? && Account.current.api_v1_restricted?
    update_has_v1_flag(v1_urls.present?, @node) if valid_v1_node
    valid_v1_node
  end

  def fetch_reader_fields(bo_ids)
    bo_ids.each_with_object({}) do |bo_id, results|
      fields_array, _record_not_found = reader_fields(bo_id)
      results[bo_id.to_s] = fields_array || []
    end
  end

	def reader_fields(bo_id, subflow_meta = false, input = nil)
		begin
      return [ safe_send(:config_item_fields, false), safe_send(:config_item_fields, true) ] if standard_custom_object?(bo_id) && subflow_meta
      return [ safe_send(bo_id, []), false ] if standard_custom_object?(bo_id) || ( Account.current.itam_powered_from_device42? && standard_itam_custom_object?(bo_id) )
			lego_entity = load_bo(bo_id)
			return empty_result(subflow_meta) if lego_entity.blank?
			process_entity_fields(lego_entity, subflow_meta, input, bo_id)
    rescue ActiveRecord::RecordNotFound
			return empty_result(subflow_meta)
		end
	end

  private

  def standard_custom_object?(bo_id)
    bo_id.in?(Sandbox::Constants::STANDARD_CUSTOM_OBJECT)
  end

  def standard_itam_custom_object?(bo_id)
    bo_id.in?(Sandbox::Constants::STANDARD_ITAM_CUSTOM_OBJECTS)
  end

  def empty_result(subflow_meta)
    [ [], subflow_meta ? [] : true ]
  end

  def process_entity_fields(lego_entity, subflow_meta, input, bo_id = nil)
    reader_fields_for_ui = process_lego_entity_fields(lego_entity, subflow_meta)
    return [reader_fields_for_ui, false] unless subflow_meta
    placeholder_fields_for_ui = co_identity_field(bo_id, lego_entity, input, false)
    id_fields_for_ui = co_identity_field(bo_id, lego_entity, input, true)
    [placeholder_fields_for_ui, id_fields_for_ui]
  end

	private

  def process_lego_entity_fields(lego_entity, subflow_meta = false)
		meta_field_names = META_FIELDS.pluck(:name)
		lego_entity_hash_with_choices = choices_for_entity(lego_entity, workspace: Workspace.current, subflow_meta: subflow_meta)
		lego_entity_hash_with_choices['fields'].each_with_object([]) do |field, fields_list|
			@reader_field_context = field
			process_field_if_valid(field, meta_field_names, fields_list)
		end
	end

	def process_field_if_valid(field, meta_field_names, fields_list)
		return unless field_valid?(field, meta_field_names)
		fields_list.push(reader_field_for_lookup_value_placeholder) if reader_lookup_field?
		fields_list.push(reader_field_for_user_email_placeholder) if reader_user_lookup_field?
		fields_list.push(reader_field_with_ui_metadata)
	end

	def field_valid?(field, meta_field_names)
		!@reader_field_context['deleted'] && (meta_field_names.include?(field['name']) || field['visible'])
	end

  def asset_fields(fields_data)
    list_asset_fields(true).each_with_object([]) do |field, fields_list|
			@is_asset_reader_field = true
			@reader_field_context = field.with_indifferent_access
			unless @reader_field_context['deleted']
				fields_list.push(reader_field_for_lookup_value_placeholder) if reader_lookup_field?
				fields_list.push(reader_field_for_user_email_placeholder) if reader_user_lookup_field?
				fields_list.push(reader_field_with_ui_metadata)
			end
			@is_asset_reader_field = false
		end
  end

  # this resolves to,
  #  - inventory_asset_fields
  #  - inventory_device_fields
  #  - inventory_resource_fields
  %w(asset device resource).each do |ci_category|
    define_method "inventory_#{ci_category}_fields" do |_fields_data|
      Va::Reader::ItamFieldsUtil.nodes_data(ci_category)
    end
  end

  def tcpr_fields(field, input, module_type)
    return [] if field.nil? || module_type.nil?
    method_name = "list_#{module_type}"
    return [] unless respond_to?(method_name)
    send(method_name, field, input)
  rescue => e
    Rails.logger.error("Error in tcpr_fields: #{e.message}")
    []
  end

  def standard_object_fields(input, object_type, scoper)
    return [] if object_type.nil?
    case object_type.to_sym
    when :assets
      return [ safe_send(:config_item_fields, input, false), safe_send(:config_item_fields, input, true) ]
    when :groups, :locations, :cabs, :departments
      method_name = "#{object_type.to_s.singularize}_fields"
      return [ safe_send(method_name, input, false), safe_send(method_name, input, true) ]
    when :requesters, :agents, :all_users
      return [ safe_send(:user_fields, object_type, input, false), safe_send(:user_fields, object_type, input, true) ]
    when :service_items
      return [ safe_send(:service_item_fields, input, scoper, false), safe_send(:service_item_fields, input, scoper, true) ]
    else
      []
    end
  end

	def first_event?
		wf_node.to_i == 1
	end

	def prev_node
		@prev_node ||= params[:prev_node]
	end

	def prev_node_id
		prev_node[:id].to_i unless prev_node.blank?
	end

	def prev_node_cond
		prev_node[:condition].to_i unless prev_node.blank? or prev_node[:condition].blank?
	end

	def next_node
		@next_node ||= params[:next_node]
	end

	def next_node_id
		next_node[:id].to_i unless next_node.blank?
	end

	def next_node_cond
		next_node[:condition].to_i unless next_node.blank? or next_node[:condition].blank?
	end

	def branch
		params[:branch]
	end

	def prev_stage_id
		params[:prev_stage_id].to_i
	end

	def type
		Workflow::WfBase::SPECIAL_NODE_TYPES_BY_VALUE[params[:type]]
	end

	def cond_expression
		@item.data.dig(:exp)
	end

	# rubocop:disable Style/HashSyntax
	# rubocop:disable Style/BlockDelimiters
	def post_persist(item = nil, token = nil)
		respond_to do |format|
  			format.json {
    			render :json => {:status => true, :token => token.to_i, :item => (item.attributes.except("account_id","created_at","updated_at") unless item.nil? )}
  			}
  		end
	end
	# rubocop:enable Style/HashSyntax
	# rubocop:enable Style/BlockDelimiters

  def create_error(error_msg = nil, type = nil)
    error_hash = {status: false, errors: error_msg}
    error_hash[type] = true  if type.present?
    respond_to do |format|
       format.json do
         render json: error_hash
       end
     end
  end

	def insertion_valid?(stage)
		return false unless prev_node_exists?(stage)
		if (node_type(prev_node_id) != :condition and !prev_node_cond.present?)
			return (stage.flow[prev_node_id].nil? or stage.flow[prev_node_id] == next_node_id)
		else
			return (prev_node_cond.present? and (stage.flow[prev_node_id].nil? or stage.flow[prev_node_id][prev_node_cond].nil? or stage.flow[prev_node_id][prev_node_cond] == next_node_id))
		end
	end

	def deletion_valid?(stage, wf_node)
		if (node_type(prev_node_id) != :condition and !prev_node_cond.present?)
			return (stage.flow[prev_node_id] == wf_node)
		else
			return (prev_node_cond.present? and (stage.flow[prev_node_id][prev_node_cond] == wf_node))
		end
	end

	def prev_node_exists?(stage)
		(stage.wf_node == prev_node_id) or (stage.nodes.find_by(wf_node: prev_node_id).present?)
	end

	def validate_request
		if @workflow.updated_at.to_i != params[:token].to_i
			create_error(t('admin.workflow.out_of_sync'))
		end
    create_error(t('flash.workflow.edit_disabled')) if @workflow.deleted
    validate_reader_count if node_type(params[:wf_node]) == :reader
  end

  def validate_subflow_publish
    return unless @composite_workflow.subflow?
    create_error(t('flash.workflow.subflow.disabled.publish')) and return unless current_account.subflows_feature?
    return if @workflow.parent_id.nil?
    workflow_ids = get_referenced_workflow_ids(@workflow.parent_id)
    non_editable_workflows = get_non_editable_workflows_from_redis
    return if non_editable_workflows.empty? # We can skip checking if no workflows are publishing currently
    non_editable_workflow_ids = non_editable_workflows.values.flatten.uniq
    create_error(t('flash.workflow.dependent_workflow_publishing')) if (workflow_ids - non_editable_workflow_ids).length != workflow_ids.length
  end

  def validate_loop_blocks
    validator = Workflow::WorkflowValidator.new(@workflow)
    create_error(I18n.t('admin.workflow.invalid_loop_canvas_msg_app_action')) unless validator.valid?
  end

  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def edit_data
    blocks = @composite_workflow.get_blocks
    @edit_data = []
    blocks.each do |block_wf_node, block|
      block = block[0]
      nodes = block.nodes.select("wf_node, label, additional_config, data, id")
      if block.invisible?
        @edit_data.push({ r: nil, c: nil, id: nil, block_type: get_wf_node_type(block.wf_node).to_s.upcase.freeze, label: block.label, wf_node: block_wf_node, stage_id: block_wf_node, target: nil, visible: 0 })
      else
        block_config = @workflow.additional_config[block_wf_node]
        next_node = block.flow[block_wf_node]
        next_node_config = next_node.blank? ? nil : @workflow.additional_config[next_node]
				block_type = @workflow.scheduled? ? Workflow::Constants::SCHEDULED_WF_TYPE.upcase : get_wf_node_type(block.wf_node).to_s.upcase.freeze
        data = { r: block_config[:r], c: block_config[:c], id: get_id(block_config), block_type: block_type.freeze, label: block.label, wf_node: block_wf_node, stage_id: block_wf_node, target: get_id(next_node_config), visible: 1 }
        if Workflow::SubflowDef::TYPES.value?(block.wf_node)
          data.merge!(input_data: block.input_data, output_data: block.output_data) if Account.current.er_subflows?
          if Account.current.er_wf_loop_node?
            update_init_data_info(block) if block.do_until? && (block.loop_data.dig('condition', 'data') || block.loop_data.dig(:condition, :data))
          	data[:loop_data] = block.loop_data
          	data[:token] = @workflow.updated_at.to_i
          end
        end
        @edit_data.push(data)
      end
      nodes.each do |node|
        wf_node = node.wf_node
        label = node.label
        additional_config = node.additional_config
        next_node = block.flow[wf_node]
        node_type = node_type(wf_node)
        label_id = node.data[:label_id] if Workflow::FUNCTIONAL_NODES.include?(node_type)
        node_config = @workflow.additional_config[wf_node]
        data = {}
      update_to_account_time(node[:data][:all]) if node_type == :reader && node[:data][:evaluate_type].eql?("custom_objects")
        if additional_config.present?
          data = { type: Workflow::WfBase::SPECIAL_NODE_TYPES_BY_KEY[additional_config[:type]]} if additional_config[:type].present?
        end
        if (node_type == :condition) && !next_node.blank?
          target_node = {
            TRUE => (get_id(@workflow.additional_config[next_node[TRUE]]) unless next_node[TRUE].blank?),
            FALSE => (get_id(@workflow.additional_config[next_node[FALSE]]) unless next_node[FALSE].blank?)
          }
          target_node = nil if target_node[TRUE].blank? and target_node[FALSE].blank? # set target as null for leaf conditions
        elsif node_type(next_node) == :event and blocks[next_node][0].invisible?
          target_node = {}
          next_block = blocks[next_node][0]
          next_block_flow = next_block.flow[next_block.wf_node]
          # This needs to be changed according to the special type stored
          data[:hidden_stage_id] = next_block.wf_node
          hidden_node_type = Workflow::WfBase::SPECIAL_NODE_TYPES_BY_VALUE.invert[next_block.additional_config[:type]] if additional_config[:type].present?
          if hidden_node_type && Workflow::WorkflowNode::HIDDEN_EVENT_NODES.include?(hidden_node_type.to_sym)
            target_node = get_id(@workflow.additional_config[next_block_flow]) if next_block_flow.present?
          elsif hidden_node_type == 'approval'
            target_node[TRUE] = get_id(@workflow.additional_config[next_block_flow[APPROVED]]) if next_block_flow[APPROVED].present?
            target_node[FALSE] = get_id(@workflow.additional_config[next_block_flow[REJECTED]]) if next_block_flow[REJECTED].present?
          end
        else
          target_config = next_node.blank? ? nil : @workflow.additional_config[next_node]
          target_node = get_id(target_config)
        end
        block_type = node_type.to_s.upcase
        data.merge!({ app_name: node.data[:app_name], actionType: node.data[:value], wf_app_icon: AssetHelper.cdn_url("wf-app-icons/#{node.data[:app_name]}-logo.svg")  }) if node_type == :orchestration
        data.merge!({ output_data: node.data[:output_data]}) if node_type == :parser
        data.merge!({output_type: node.data[:output_type]}) if node_type == :expression
        update_subflow_details(data, node, node_type) if (Account.current.er_subflows? || Account.current.er_wf_loop_node?) && block_node_type?(node_type)
        update_reader_node_type(data, node) if node_type == :reader
        data.merge!({has_v1_api: !!node.additional_config[:has_v1_api]}) if Account.current.api_v1_deprecated_wf_feature? && (node_type == :action || node_type == :webrequest) && additional_config.present?
        @edit_data.push({r: node_config[:r], c: node_config[:c], id: get_id(node_config), block_type: block_type, label: label, wf_node: wf_node, stage_id: block_wf_node, target: target_node, label_id: label_id }.merge(data))
      end
    end
  end

  def sr_lookup_meta_data(filter_data, fields, catalog_item)
    return filter_data if fields.blank?
    filter_data.each do |data|
      value = data[:value]
      next unless (data[:field_type] == "custom_multi_lookup") && value.present?
      name = get_name_from_subflow_def(data).first
      field = fields&.detect { |field| field.name == name }
      next if field.blank? || !field.all_lookup_field?
      init_data = field.bo_lookup? ? bo_source_values(field.bo_id, value) : LookupFields::ViewHandler.get_datasource_value(field.data_source, value)
      data[:init_data] = init_data.map { |id, name| { id: id, name: name } }
    end
    return filter_data
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity

  def update_subflow_details(data, node, node_type)
    subflow = Account.current.workflows.find_by(id: node.node_mapping.subflow_id)
    return if subflow.nil?
    node_types = (node_type == :loop_block) ? [Workflow::SubflowDef::TYPES[:for_loop], Workflow::SubflowDef::TYPES[:do_while_loop]] : [Workflow::SubflowDef::TYPES[:subflow]]
    subflow_def = subflow.subflow_defs.find_by(wf_node: node_types)
    data.merge!({
      subflow_name: subflow.name,
      subflow_description: subflow.description,
      subflow_id: subflow.id,
      output_data: subflow_def.output_data,
      node_id: subflow_def.wf_node
    })
    data[:loop_data] = subflow_def.loop_data if subflow_def.loop_data&.present?
    data[:node_meta] = get_latest_node_range(subflow)
  end

	def update_to_account_time(filter_conditions)
		filter_conditions.each do |filter|
			if convertable_date?(filter.with_indifferent_access)
				filter[:value] = to_account_time(filter[:value], Account.current.date_type(:short_day_separated))
			end
		end
	end

	def update_time_to_utc(params)
		filter_conditions = JSON.parse(params['data']) rescue nil
		return unless custom_objects_filter_query?(filter_conditions)
		filter_conditions['all'].each do |filter|
			if convertable_date?(filter.with_indifferent_access)
				filter['value'] = to_account_utc_time(filter['value'], LEGO_DATE_TIME_FORMAT)
			end
		end
		params['data'] = filter_conditions.to_json
	end

	def custom_objects_filter_query?(filter_conditions)
		filter_conditions.present? && filter_conditions['evaluate_type'].eql?('custom_objects')
	end

	def convertable_date?(filter)
		ABSOLUTE_OPERATORS.include?(filter['operator']) && filter[:type].eql?('date_time') && filter[:parent_type].nil?
	end

 # rubocop:disable all
	def next_nodes_until_block(curr_event, node_id)
		nodes = []
		nodes_queue = []
		nodes_queue.push(node_id) unless node_type(node_id) == :event
		while !nodes_queue.blank?
			node = nodes_queue.delete_at(0)
			type = node_type(node)
			nodes.push(node) unless node.nil? or type == :event
			if type == :condition
				cond_node = curr_event.flow[node]
				unless cond_node.blank?
					true_node = cond_node[TRUE]
					nodes_queue.push(true_node) unless true_node.blank? or node_type(true_node) == :event
					false_node = cond_node[FALSE]
					nodes_queue.push(false_node) unless false_node.blank? or node_type(false_node) == :event
				end
			elsif type == :action || Workflow::FUNCTIONAL_NODES.include?(type)
				unless curr_event.flow[node].blank?
					curr_event.flow[node].is_a?(Hash) ?  nodes_queue.push(curr_event.flow[node].values).flatten! : nodes_queue.push(curr_event.flow[node])
				end
			end
		end
		nodes
	end
 # rubocop:enable all

	def bulk_delete_events(event_ids)
		d_events = @workflow.events.where(:wf_node => event_ids)
		unless d_events.blank?
			d_nodes = event_ids.map(&:to_i)
			d_nodes.push(get_nodes(d_events.map(&:id).join(",")).collect(&:second))
			d_nodes.flatten!
			d_nodes.each { |d_node| delete_config(d_node) }
			d_events.destroy_all
		end
	end

	def update_config(c_hash)
		@workflow.additional_config.update(c_hash)
		@workflow_modified = true
	end

	def update_additional_config(node)
		node.additional_config = {} if node.additional_config.blank?
		node.additional_config[:visible] = params[:visible].to_i unless params[:visible].blank?
		node.additional_config[:type] = type unless params[:type].blank?
	end

	def delete_config(node)
		@workflow.additional_config.delete(node)
	end

	def workflow_modified?
		@workflow_modified == true || (User.current && ( User.current.id != @workflow.last_updated_user_id ))
	end

	def default_wlm_workflow
		if module_type.eql?(:task)
			task_parent_entity = Va::TaskWfAutomationDefinition::TASK_PARENT[params[:task_parent_id]]
			DEFAULT_WORKFLOW_FOR_MODULE[:task][task_parent_entity].deep_dup
		else
			DEFAULT_WORKFLOW_FOR_MODULE[module_type].deep_dup
		end
	end

	def update_wlm_config
		wf_mod_name = module_type.eql?(:task) ? "task_#{Va::TaskWfAutomationDefinition::TASK_PARENT[params[:task_parent_id]]}" : module_type
		wf_cache_key = Itil::RedisKeys::WLM_WORKFLOWS_MAP % { account_id: Account.current.id }
		BaseRedis.add_to_hash(wf_cache_key, wf_mod_name, @workflow.id)
		BaseRedis.set_expiry(wf_cache_key, 60) # key will expire in 60 secs
		new_mapping = BaseRedis.get_full_hash(wf_cache_key)
		wlm_config = ::Config.workload_management_config&.with_indifferent_access
		wlm_config[:workload_settings] ||= {}
		wlm_config[:workload_settings][:workflow_mappings].present? ? wlm_config[:workload_settings][:workflow_mappings].merge!(new_mapping) : wlm_config[:workload_settings].merge!(workflow_mappings: new_mapping)
		current_account.configs.workload_management = wlm_config.deep_symbolize_keys
	end

	def get_id(config)
		return nil if config.blank?
		"C" + config[:c].to_s + "R" + config[:r].to_s
	end

	def symbolize_hash(hsh)
		hsh = params_hash(hsh)
		hsh.inject({}) { |n_hsh, (k, v)| n_hsh[k.to_i] = v.symbolize_keys; n_hsh}
	end

	def get_nodes(event_ids)
		ActiveRecord::Base.connection.execute("select wf_event_id, wf_node, label from workflow_nodes where account_id = %s and wf_event_id in (%s)"%[Account.current.id,event_ids])
	end

	def modify_delete_flow(stage, target_node)
		if prev_node_cond.blank?
			if target_node.blank?
				stage.flow.delete prev_node_id
			else
				stage.flow[prev_node_id] = target_node
			end
		else
			if target_node.blank?
				stage.flow[prev_node_id].delete prev_node_cond
				stage.flow.delete(prev_node_id) if stage.flow[prev_node_id].blank?
			else
				stage.flow[prev_node_id][prev_node_cond] = target_node
			end
		end
	end

	def modify_stage_flow
		#can be passed as param
		wf_node_id = @node.wf_node
		unless prev_node.blank?
			if prev_node_cond.blank?
				@block.flow[prev_node_id] = wf_node_id
			else
				@block.flow[prev_node_id] = {} if @block.flow[prev_node_id].blank?
				@block.flow[prev_node_id][prev_node_cond] = wf_node_id
			end
		end
		unless next_node.blank?
			if next_node_cond.blank?
				@block.flow[wf_node_id] = next_node_id
			else
				@block.flow[wf_node_id] = {} if @block.flow[wf_node_id].blank?
				@block.flow[wf_node_id][next_node_cond] = next_node_id
			end
		end
	end

  def validate_timer_params
    node = @block.nodes.find_by(wf_node: params[:wf_node].to_i)
    return true if node.present?
    node_data = ActiveSupport::JSON.decode(params[:data])
    time = node_data['time']
    limit = TIMER_LIMIT.deep_stringify_keys[time['format']]
    value = time["value"].to_i
    create_error(I18n.t('js_translations.timer_node.min_delay_limit', min: limit['min'] , units: limit['unit'])) and return if value < limit['min']
    create_error(I18n.t('js_translations.timer_node.max_delay_limit', max: limit['max'] , units: limit['units'])) and return if value > limit['max']
    create_error(I18n.t('js_translations.timer_node.max_timer_node_per_workflow', number: Workflow::Constants::NODE_COUNT_LIMIT_PER_BRANCH[:timer])) and return if node_limit_exceeded?(:timer)
  end

  def node_limit_exceeded?(type)
    count = @workflow.nodes.where(wf_node:  Workflow::WORKFLOW_CONSTANTS[type]).count
    # return false if overall count is less than node limit
    return false if count <= Workflow::Constants::NODE_COUNT_LIMIT_PER_BRANCH[type]
    next_node = params.dig(:next_node, :id)&.to_i
    prev_node = params.dig(:prev_node, :id)&.to_i
    node_limit_obj = Workflow::NodeLimit.new({type: type, flow: wf_flow, next_node: next_node, prev_node: prev_node, limit: Workflow::Constants::NODE_COUNT_LIMIT_PER_BRANCH[type]})
    node_limit_obj.exceed_limit?
  end

  def wf_flow
    event_flows = @composite_workflow.flows
    event_flows.inject(:merge)
  end

  def validate_reader_count
    return if params[:data].blank?
    node_data = ActiveSupport::JSON.decode(params[:data]).deep_symbolize_keys
    return if node_data[:all].blank?
    count = 0
    node_data[:all].each do |data|
      count += 1 + (data.dig(:nested_rules)&.size || 0)
    end
    create_error(I18n.t('admin.workflow.reader_node_condition_limit', number: MAX_CONDIITONS_PER_READER), :limit_error) if count > MAX_CONDIITONS_PER_READER
  end

  def validate_node_count_by_type
    # This method validated the node count by type
    node_type = node_type(params[:wf_node])
    node_count = @workflow.nodes.where("wf_node between #{Workflow::WORKFLOW_CONSTANTS[node_type].first} and #{Workflow::WORKFLOW_CONSTANTS[node_type].last}").count
    node = @block.nodes.find_by(wf_node: params[:wf_node])
    create_error(I18n.t('admin.workflow.node_limit_reached', placeholder: node_type.to_s), :limit_error) if node_count >= Workflow::WF_NODE_LIMIT[node_type] && node.nil?
  end

  def validate_subflow_node_addition
    validate_allowed_nodes if @composite_workflow.subflow?
    validate_subflow_node_count if @composite_workflow.subflow?
    validate_node_count_by_type if node_type(params[:wf_node]).eql?(:subflow)
    validate_subflow_addition_based_on_workspace_and_type if node_type(params[:wf_node]).eql?(:subflow)
    create_error(t('flash.workflow.loop_creation_not_allowed')) if node_type(params[:wf_node]).eql?(:loop_block) && !Account.current.loop_blocks_feature?
  end

  def validate_node_addition_within_loop
    return unless @workflow.loop_block?
    create_error(t('flash.workflow.loop_configuration_not_allowed')) unless Account.current.loop_blocks_feature?
  end

  def validate_node_update
    node_type = node_type(params[:wf_node])
    return unless [:subflow, :reader].include?(node_type)
    create_error(I18n.t('admin.workflow.node_update_failed_subflow')) and return if node_type == :subflow && !Account.current.subflows_feature?
    create_error(I18n.t('admin.workflow.node_update_failed_reader')) if node_type == :reader && !Account.current.business_object_feature?
  end

  def valid_task_subflow?
    return true if @workflow.module_id != Workflow::WF_MODULES_LIST['ittask']
    @workflow.additional_config[:task_parent_id] == @subflow.additional_config[:task_parent_id]
  end

  # rubocop:disable all
  def validate_subflow_addition_based_on_workspace_and_type
    # This method validates whether the subflow can be added based on workspace and type.
    # It will be checked in workflows while a subflow is stitched.
    # Subflow inside a workspace and global workspace can be stitched.
    # Incase of global workspace, only global subflows can be stitched.
    # If the subflow already has approval steps or timer steps, it cannot be stitched in a scheduled workflow
    create_error(t('flash.workflow.subflow_id_required')) and return if params[:subflow_id].blank?
    @subflow = Account.current.workflows.find_by(id: params[:subflow_id])
    create_error(t('flash.workflow.subflow_not_available')) and return if @subflow.nil?
    create_error(t('flash.workflow.subflow_not_published')) and return if @subflow.status != Workflow::STATES[:active]
    current_workspace_display_id = Workspace.current.display_id
    create_error(t('flash.workflow.subflow_workspace_constraint')) and return if current_workspace_display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && @subflow.workspace.display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    create_error(t('flash.workflow.subflow_workspace_constraint')) and return if current_workspace_display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID && ![Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, current_workspace_display_id].include?(@subflow.workspace.display_id)
    create_error(t('flash.workflow.subflow_module_constraint')) and return if @workflow.module_id != @subflow.module_id
    create_error(t('flash.workflow.task_subflow_constraint')) and return unless valid_task_subflow?
    return unless Workflow::TYPES[:scheduled].include?(@workflow.workflow_type)
    @subflow.nodes.where("wf_node between #{Workflow::WORKFLOW_CONSTANTS[:action].first} and #{Workflow::WORKFLOW_CONSTANTS[:action].last}").each do |node|
      node.data[:actions].each do |action|
        create_error(t('flash.workflow.approval_steps_present'), SUBFLOW_VALIDATION_ERROR) and return if SEND_APPROVAL_ACTIONS.include?(action[:name])
      end
    end
    create_error(t('flash.workflow.timer_steps_present'), SUBFLOW_VALIDATION_ERROR) if @subflow.nodes.where("wf_node between #{Workflow::WORKFLOW_CONSTANTS[:timer].first} and #{Workflow::WORKFLOW_CONSTANTS[:timer].last}").count > 0
  end

  def validate_allowed_nodes
    # This method validates whether the current node is allowed in subflow or loop block.
    # For subflows: Fetches referenced scheduled workflows and blocks timer/approval nodes
    # For loop blocks: Only timer nodes are not allowed
    if @composite_workflow.loop_block?
      validate_loop_block_allowed_nodes
    elsif @composite_workflow.subflow?
      validate_subflow_allowed_nodes
    end
  end

  def validate_subflow_allowed_nodes
    wf_node_type = node_type(params[:wf_node])
    return unless %i[action timer].include?(wf_node_type)

    # Check for parent loop workflows with event_based type
    # timer is not allowed in subflows referenced by loop workflows
    parent_loop_workflow_ids = fetch_parent_loop_workflow_ids(@workflow.parent_id)
    if parent_loop_workflow_ids.any?
      parent_loop_workflows = Account.current.workflows.where(id: parent_loop_workflow_ids).where.not(status: Workflow::STATES[:archive]).where(workflow_type: Workflow::TYPES[:event_based])
      create_error(t('flash.workflow.timer_node_not_allowed_in_loop')) and return true if wf_node_type.eql?(:timer) && parent_loop_workflows.exists?
    end

    workflows = fetch_referenced_scheduled_workflow_ids(@workflow.parent_id)

    return if workflows.empty? # No dependent workflows

    if wf_node_type.eql?(:action)
      data = ActiveSupport::JSON.decode(params[:data]).deep_symbolize_keys!
      data[:actions].each do |action|
        create_error(t('flash.workflow.approval_node_not_allowed')) and return true if SEND_APPROVAL_ACTIONS.include?(action[:name])
      end
    end
    create_error(t('flash.workflow.timer_node_not_allowed')) if wf_node_type.eql?(:timer)
  end

  def validate_loop_block_allowed_nodes
    wf_node_type = node_type(params[:wf_node])
    return unless wf_node_type.eql?(:subflow) && params[:subflow_id].present?
    subflow = Account.current.workflows.find_by(id: params[:subflow_id])
    return if subflow.blank?

    has_timer_nodes = subflow.nodes.where(wf_node: Workflow::WORKFLOW_CONSTANTS[:timer]).exists?
    create_error(t('flash.workflow.timer_node_not_allowed_in_loop')) and true if has_timer_nodes
    scheduled_workflows = fetch_referenced_scheduled_workflow_ids(@workflow.id)
    return if scheduled_workflows.empty? # No dependent workflows

    action_nodes = subflow.nodes.where(wf_node: Workflow::WORKFLOW_CONSTANTS[:action])
    return if action_nodes.empty?
    action_nodes.each do |action_node|
      action_node.data[:actions].each do |action|
        create_error(t('flash.workflow.approval_steps_present')) and return true if SEND_APPROVAL_ACTIONS.include?(action[:name])
      end
    end
  end
  # rubocop:enable all

  def validate_subflow_node_count
    # This method validates the max subflow nodes allowed in a workflow.
    wf_node_type = Workflow::TYPES.key(@workflow.workflow_type)
    node_count = @workflow.nodes.count
    node = @block.nodes.find_by(wf_node: params[:wf_node])
    limit = Workflow::Constants::NODE_TYPE_LIMITS[wf_node_type][:limit]
    workflow_type = Workflow::Constants::NODE_TYPE_LIMITS[wf_node_type][:workflow_type]
    create_error(I18n.t('admin.workflow.subflow_node_limit_reached', limit: limit, workflow_type: workflow_type), :limit_error) if node_count >= limit && node.nil?
  end

  # def bucketed_scoper
  #   time_zone = User.current ? User.current.time_zone : (Account.current ? Account.current.time_zone : Time.zone)
  #   current_time_utc = Time.now.in_time_zone(time_zone).utc
  def bucketed_scoper
    current_time_utc = Time.now.in_time_zone(TimeZone.find_time_zone).utc

    scoper.includes(:last_updated_user, :nodes).sort_by do |wf|
      if wf.active? && wf.scheduled? && wf.workflow_type == Workflow::SCHEDULE_TYPES[:daily]
        # for daily workflows sort by execution time.
        wf.main_event.schedule_data.next_occurrence.utc - current_time_utc
      else
        Workflow::Constants::MAX_TIME_DIFF
      end
    end
  end

  def validate_placeholders_for_test_app_action
    restricted_fields = extract_restricted_field_group_placeholders(params.to_json)
    return if restricted_fields.blank?

    message = I18n.t('js_translations.document_template.private_placeholder_error_info',  field_placeholders: restricted_fields.join(', ') )
    render_test_app_response(400, false, message)
  end

  def validate_placeholders_for_delete_node
    existing_restricted_fields = extract_existing_restricted_fields_from_node
    render_restricted_fields_error('js_translations.document_template.private_placeholder_usage_warning', existing_restricted_fields) if existing_restricted_fields.present?
  end

  def validate_placeholders_for_create_update_node
    existing_restricted_fields = extract_existing_restricted_fields_from_node
    render_restricted_fields_error('js_translations.document_template.private_placeholder_usage_warning', existing_restricted_fields) and return if existing_restricted_fields.present?

    validate_restricted_fields_in_request(params[:data])
  end

  def extract_existing_restricted_fields_from_node
    existing_node = @block.nodes.find_by(wf_node: params[:wf_node])
    existing_node.present? ? extract_restricted_field_group_placeholders(existing_node.data.to_json) : nil
  end

  def validate_restricted_fields_in_request(data)
    restricted_fields = extract_restricted_field_group_placeholders(data)
    return if restricted_fields.blank?

    render_restricted_fields_error('js_translations.document_template.private_placeholder_error_info', restricted_fields)
  end

  def render_restricted_fields_error(key, restricted_fields)
    create_error(I18n.t(key,  field_placeholders: restricted_fields.join(', ') ), :restricted_fields_error)
  end

  def update_proceed_when
    return unless Account.current.parallel_approvals?
    return unless node_type(@node.wf_node) == (:action)

    target_node = @block.flow[@node.wf_node]
    return if target_node.nil?

    next_node_type = node_type(target_node)
    return unless next_node_type.eql?(:event)

    next_event = @workflow.events.find_by(wf_node: target_node.to_i)
    next_event.data[:proceed_when] = @node.data[:proceed_when] if next_event.present? && next_event.approval_event?
    next_event
  end

  def set_proceed_when(node_type, hidden_stage_flow, hidden_event)
    return unless Account.current.parallel_approvals? && node_type == 'approval'
    if hidden_stage_flow == 'prev'
      prev_node = @block.nodes.find_by(wf_node: prev_node_id)
      hidden_event.data[:proceed_when] = prev_node.data[:proceed_when]
    else
      hidden_event.data[:proceed_when] = @node.data[:proceed_when]
    end
  end

  def should_build_node_mapping?
    return false unless (Account.current.er_subflows? || Account.current.er_wf_loop_node?) && @node.node_mapping.blank?
    current_node_type = node_type(params[:wf_node])
    current_node_type.in?([:subflow, :loop_block])
  end

  def block_node_type?(node_type)
    [:subflow_def, :subflow, :for_loop, :loop_block, :do_while_loop].include?(node_type)
  end

  def get_wf_node_type(wf_node)
    node_type(wf_node) || Workflow::SubflowDef::TYPES.key(wf_node)&.to_sym
  end

  def update_reader_node_type(data, node)
    data[:return_type] = node.data[:return_type] if node.data[:return_type].present?
  end

  # Queue workflow validation in background
  def enqueue_workflow_validation(parent_workflow_id = nil, **options)
    workflow = options[:workflow]
    return if workflow.nil? || workflow.subflow? || workflow.loop_block?

    begin
      SidekiqWorker.enqueue(
        Workflow::ValidationWorker,
        {
          workflow_id: workflow.id,
          parent_workflow_id: parent_workflow_id,
          enqueued_at_updated_at: workflow.updated_at.to_i
        }
      )
    rescue => e
      Rails.logger.error "Failed to queue workflow validation for workflow #{workflow.id} - Error: #{e.message}"
    end
  end
end
# rubocop:enable Style/FrozenStringLiteralComment
