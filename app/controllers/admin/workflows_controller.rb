class Admin::WorkflowsController < Admin::AdminController
  set_current_tenant_through_filter

  include Va::WfAutomationDefinition
  include Helpdesk::ReorderUtility
  include Workflow::ControllerMethods
  include Marketplace::ApiActions
  include Itil::PlaceHoldersHelper
  include ApplicationHelper
  include Va::OrchestrationNode
  include Admin::WorkflowsHelper
  include Itil::BusinessObject::Helpers
  include Itil::OrchestrationServerConstants
  include Va::WebrequestNode
  include Va::ExpressionNode
  include HttpProxyMethods
  include Va::OrchestrationConstants
  include Workflow::OsrCommonMethods
  include Itil::RouteHelper
  include Workflow::WorkflowFilters
  include FreshmarketerConcern
  include GettingStarted::AccountOnboardingConcern
  include Workflow::RangeQueryHelper

  before_action :check_workflow_feature, :set_current_account_as_tenant
  verify_workspace_access! mod: :automators
  before_action :check_business_object_feature, only: [:nodes_data], unless: -> { Account.current.subflows_enabled? || Account.current.loop_blocks_enabled? }
  before_action :set_module_type, only: [:index, :edit, :show, :test_app_action, :reorder, :reorder_list]
  before_action :redirect_if_missing_workspace, only: [:index, :reorder, :reorder_list], if: :missing_workspace?
  before_action :redirect_for_reorder, only: [:reorder, :reorder_list], if: :reorder_redirection_conditions_met?
  before_action :create_workflow, only: [:create]
  before_action :load_workflow, only: [ :update, :edit, :show, :activate_deactivate, :clone_workflow, :publish, :destroy, :event, :node, :node_info, :delete_event, :delete_node, :toggle_condition, :create_special_node, :delete_special_node, :create_slack_v2_workflow, :create_pagerduty_workflow, :create_version, :nodes_data, :store_data, :journey_metadata, :subflow_def]
  before_action :validate_subflow_update, only: [:update], if: -> { Account.current.er_subflows? }
  before_action :validate_workflow_edit, only: [:update, :edit, :show, :activate_deactivate, :clone_workflow, :publish, :destroy, :event, :node, :delete_event, :delete_node, :toggle_condition, :create_special_node, :delete_special_node, :create_slack_v2_workflow, :create_pagerduty_workflow, :create_version, :subflow_def], if: -> { Account.current.er_subflows? }
  before_action :validate_create_version, only: [:create_version]
  before_action :validate_clone_workflow, only: [:clone_workflow], if: -> { Account.current.er_subflows? }
  before_action :set_workflow_type
  before_action :load_filters, only: [:edit, :show, :store_data]
  before_action :validate_request, only: [ :update, :publish, :event, :node, :delete_event, :delete_node, :toggle_condition, :create_special_node, :delete_special_node, :journey_metadata, :subflow_def]
  before_action :validate_workflow_publish, only: [:publish], if: -> { Account.current.er_subflows? }
  before_action :validate_activation_request, only: [:activate_deactivate], if: -> { Account.current.er_subflows? }
  before_action :validate_subflow_publish, only: [:publish], if: -> { Account.current.er_subflows? || Account.current.er_wf_loop_node? }
  before_action :validate_loop_blocks, only: [:publish], if: -> { Account.current.er_wf_loop_node? }
  before_action :load_block, only: [ :node, :delete_event, :delete_node, :toggle_condition, :create_special_node, :delete_special_node ]
  before_action :load_node, only: [ :delete_node ]
  before_action :validate_delete_node_flow, only: [:delete_node]
  before_action :validate_draft, only: [:delete_node, :delete_event, :delete_special_node, :create_special_node]
  before_action :validate_orchestration_apps, only: [:activate_deactivate, :publish]
  before_action :validate_timer_params, only: [ :node, :create_special_node] , if: Proc.new { params[:type] == "timer" }
  before_action :validate_api_v1_deprecated_wf_feature, only: :validate_v1_url
  before_action :validate_node_update, only: [:node, :create_special_node], if: -> { Account.current.er_subflows? }
  before_action :validate_subflow_node_addition, only: [:node, :create_special_node], if: -> { Account.current.er_subflows? || Account.current.er_wf_loop_node? }
  before_action :validate_node_addition_within_loop, only: [:node, :create_special_node, :delete_node, :delete_special_node], if: -> { Account.current.er_wf_loop_node? }
  after_action :save_onboarding_progress, only: [:create], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service
  before_action :validate_placeholders_for_create_update_node, only: [:node, :create_special_node], if: -> { !Account.current.old_sandbox? && !User.current.privilege?(:manage_restricted_field_group_placeholders) }
  before_action :validate_placeholders_for_test_app_action, only: [:test_app_action], if: -> { !Account.current.old_sandbox? && !User.current.privilege?(:manage_restricted_field_group_placeholders) }
  before_action :validate_placeholders_for_delete_node, only: [:delete_node], if: -> { !Account.current.old_sandbox? && !User.current.privilege?(:manage_restricted_field_group_placeholders) }
  before_action :diable_workflow_edit?, only: [:edit, :activate_deactivate]
  before_action :update_loop_block_node_label, only: [:update], if: -> { Account.current.er_wf_loop_node? }

  def index
    common_filter_index(scoper.includes(:last_updated_user))
    respond_to do |format|
        format.html #index.html.erb
        format.json  { render :json => @workflows.to_json }
    end
  end

  def edit
    if (!Account.current.er_subflows? && edit_access_disabled?(@workflow)) || workspace_access?
      flash[:error] = t('flash.workflow.edit_disabled')
      redirect_to resource_locator("admin_#{module_type}_automator", :index, id: @workflow, workspace_id: @workflow.workspace_id)
      return
    end
    if Account.current.er_subflows? && @composite_workflow.subflow? && Account.current.subflows_in_grace_period?
      redirect_to resource_locator("admin_#{module_type}_automator", :index, id: @workflow, workspace_id: @workflow.workspace_id)
      return
    end
    if Account.current.er_subflows? && @edit_workflow_disabled
      flash[:error] = @composite_workflow.subflow? ? t('flash.workflow.dependent_workflow_publishing') : t('flash.workflow.workflow_edit_blocked')
      redirect_to resource_locator("admin_#{module_type}_automator", :index, id: @workflow, workspace_id: @workflow.workspace_id)
      return
    end
    if Account.current.er_subflows? && @composite_workflow.subflow? && @workflow.status == Workflow::STATES[:active]
      create_version_validation = get_error_message
      if create_version_validation.present?
        flash[:error] = create_version_validation
        redirect_to resource_locator("admin_#{module_type}_automator", :index, id: @workflow, workspace_id: @workflow.workspace_id)
        return
      end
      check_and_create_version_for_draft
      redirect_to resource_locator("admin_#{module_type}_automator", :edit, id: @cloned_workflow, workspace_id: @cloned_workflow.workspace_id)
      return
    end
    flash.keep(:notice)
    @show_page = true if @workflow.archive?
    edit_data
    render partial: 'workflow'
  end

  def show
    @show_page = true
    edit_data
    respond_to do |format|
      format.html { render partial: 'workflow' }
      format.json { render json: @edit_data }
    end
  end

  def activate_deactivate
    @workflow.status = params[:wf_base][:status]
    @workflow.position = @workflow.active? ? (scoper.maximum(:position).to_i + 1) : nil
    result = @workflow.save

    type = (@workflow.active? ? 'activation' : 'deactivation')

    if result
      flash[:notice] = t("flash.general.#{type}.success", human_name: human_name)
    else
      flash[:error] = t("flash.general.#{type}.failure", human_name: human_name)
    end

    flash[:highlight] = "#{module_type}_workflow_#{@workflow.id}"

    workflow_type = @workflow.scheduled? ? Workflow::Constants::SCHEDULED_WF_TYPE : Workflow::Constants::EVENT_BASED_WF_TYPE
    respond_to do |format|
      format.html do
        if params['show'] == "true"
          redirect_to resource_locator("admin_#{module_type}_automator", :index, id: @workflow, workspace_id: @workflow.workspace_id)
        else
          redirect_to resource_locator('admin_automators', :index, workflow_type: workflow_type ) + "##{module_type}_automators"
        end
      end
      format.json do
        render json: WorkflowBlueprint.render_as_json(@workflow, view: :associated_skeleton, root: 'workflow')
      end
    end
  end

  def reorder
    @workflows = []

    unless controller_name == 'workflows'
      workflows = scoper.includes(:last_updated_user)

      @workflows = workflows.select do |wf|
        wf.active? && !wf.child? && (params[:workspace_id].to_i == wf.workspace_id)
      end
    end

    respond_to do |format|
      format.html # reorder.html.erb
      format.json { render json: @workflows }
    end
  end

  def orch_center_feedback
    feedback = {}
    feedback[:feedback_msg] = params[:feedback]
    feedback[:feedback_subject] = "[Orchestraion Center]: "
    feedback[:feedback_mail_type] = "Orchestraion Center"
    feedback[:feedback_send_email] = Freshservice::Support.email
    SubscriptionNotifier.get_feedback(current_account, current_user, feedback).deliver_custom
    head :ok
  end

  def validate_v1_url
    urls = params[:data].present? ? check_v1_v2 : []
    if urls.empty?
      api_validation_response({ status: true}, :ok )
    else
      api_validation_response({ status: false, recommended_url: urls}, :bad_request )
    end
  end

  def load_filters
    return if skip_load_workflow_filters?
    @orch_apps_obj ||= load_orchestration_apps
    @wf_params_hash ||= wf_params_hash
    @module_specific_nodes ||= mod_specific_nodes
    @common_params_hsh ||= common_params_hsh
    return unless Account.current.er_subflows? && !@composite_workflow.subflow?
    @subflow_def_max_keys ||= get_max_keys
    @subflows = subflows_payload_for_parent_workflow_state
  end

  def wf_placeholders(options = nil)
    hr_data_management_supported = Account.current.old_sandbox? ? false : true
    itil_placeholders = "WorkspaceStrategies::Helpers::Workflow::#{Account.current.mode.to_s.camelize}::BaseConfiguration".constantize.fetch('itil_placeholders?')
    placeholders = {
      ticket: (module_type == :change) ? ticket_placeholders(true, hr_data_management_supported) : itil_ticket_placeholders(hr_data_management_supported).merge(onboarding_placeholders),
      task: task_placeholders(@task_parent_entity.to_s),
      parent_child_ticket: parent_child_ticket_placeholders
    }
    placeholders.merge!({
      change: change_placeholders,
      release: release_placeholders,
      problem: problem_placeholders,
      parent_change_ticket: parent_change_ticket_placeholders,
      parent_change_problem: parent_change_problem_placeholders
    }) if itil_placeholders.present?
    placeholders.merge!({associated_successor_tickets: associative_ticket_placeholders('ticket'), associated_predecessor_tickets: associative_ticket_placeholders('ticket.predecessor_ticket')}) if current_account.features_included?(:employee_onboarding) || current_account.features_included?(:offboarding)
    if options.present? && options.is_a?(String)
      placeholders["parent_#{options}"] = placeholders[@task_parent_entity]
    elsif options.present? && options.is_a?(Hash)
      placeholders.merge!(options) if options.present?
    end
    remove_event_pf_placeholder(placeholders) if @workflow.scheduled?
    placeholders
  end

  def wf_params_hash(options = nil) # used in workflow store
    unless options.present?
      options = {
        placeholders: wf_placeholders,
        associated_dropdown: target_actions,
        placeholder_dropdown: associate_placeholders,
        events: events_list,
        actions: actions_list,
        conditions: filter_list,
        associated_actions: wf_associated_actions,
        associated_ticket_actions: (module_type == :change) ? tickets_actions : nil
      }
    end
    options[:entity_meta] = fetch_config('entity_meta_data', agent_records: all_agents_records)
    options.merge!(common_params_hsh)
    options.merge!({ orchestration: orchestration_node_actions,
                     orch_apps: ((@orch_apps_obj.present? && @orch_apps_obj[:installed_apps].present?) ? @orch_apps_obj[:installed_apps] : []),
                     non_installed_used_apps: non_installed_used_apps }) if workflow_apps_feature
    options.merge!({ reader_choices: reader_choices, readers: reader_list })
    options.merge!({ subflow_choices: subflow_choices, readers: reader_list, loop_data: loop_block_def }) if Account.current.er_wf_loop_node?
    options.merge!({ expr_operations: fetch_expression_operations })
    options.merge!({ business_hour_choices: bh_choices })
    options.merge!({ time_zone_choices: time_zone_choices, days_choices: days_attr_choices,
                     months_choices: months_attr_choices, user_time_zone: TimeZone.find_time_zone })
    options.merge!({ workspace_data: { current: Workspace.current.try(:display_id), global: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }}) unless options.key?(:workspace_data)
    options.merge!({reader_fields_data: reader_fields_data}) if Account.current.workflow_store_sideload? && Account.current.workflow_store_reader_sideloaded?
    options[:system_events] = system_events_list if Account.current.er_system_events?
    options
  end

  def store_data
    respond_to do |format|
      format.json { render json: { workflow_data:  wf_params_hash }.to_json }
    end
  end

  # :nocov:
  def reader_fields_data
    reader_data = {}
    reader_fields = @workflow.nodes.readers.each_with_object({}) do |node, hsh|
      node_type = node_type(node.wf_node)
      update_to_account_time(node.data[:all]) if node.data[:evaluate_type].eql?('custom_objects')
      type = node_type.to_s.pluralize
      hsh[type] ||= []
      label_id = node_label_id(node.data[:label_id], node_type)
      node_data = { id: label_id, node_id: node.wf_node, label: label_id.dup.concat(' - ').concat(node[:label]) }
      node_data[:source] = node.data[:evaluate_type].to_s.singularize if node.data[:evaluate_type].present?
      node_data[:bo_id] = node.data[:evaluate_on].to_s if node.data[:evaluate_type].present? && node.data[:evaluate_type].eql?('custom_objects')
      reader_data[node.data[:evaluate_on]] ||= safe_send("reader_fields", node.data[:evaluate_on])
      node_data[:fields], record_not_found = reader_data[node.data[:evaluate_on]]
      hsh[type] << node_data unless record_not_found
    end
    reader_fields
  end
  # :nocov:

  def reorder_list
    compare_and_reorder
  end

  def bh_choices
    Workspace.current.business_calendar.map {  |obj| { name: obj.id, value: RailsFullSanitizer.sanitize(obj.name) } }
  end

  def time_zone_choices
    ActiveSupport::TimeZone.all.map { |zone_info| { value: zone_info.to_s, name: zone_info.name } }
  end

  def days_attr_choices
    days_arr = []
    days_arr << {name: 0, value: I18n.t('date.abbr_day_names')[0] }
    (1..6).each { |i| days_arr << {name: i, value: I18n.t('date.abbr_day_names')[i] } }
    days_arr
  end

  def months_attr_choices
    months_arr = []
    (1..12).each { |i| months_arr << { name: i, value: I18n.t('date.abbr_month_names')[i] } }
    months_arr
  end

  def test_app_action
    render_hash_data = construct_render_hash(params[:test_params])
    if(params['node_type'] == 'webrequest')
      flint_url = webrequest_test_prepare_flint_url!(render_hash_data)
      return if flint_url.nil?
      WEBREQUEST_TEST_PARAMS_KEYS.each do |key|
        next if key.eql?(:authentication) && params['credential_id'].present?
        return unless resolve_webrequest_test_param!(render_hash_data, key)
      end
      resolve_params_placeholder(params, render_hash_data, :headers)
      resolve_params_placeholder(params, render_hash_data, :authentication)
      return unless normalize_webrequest_test_params_json!
      request_id = UUIDTools::UUID.timestamp_create.hexdigest
      params[:request_id] = request_id
      check_url = URI::DEFAULT_PARSER.unescape(params[:url])
      params[:url] = URI::DEFAULT_PARSER.escape(params[:url]) if check_url.eql?(params[:url])
      request_params = webreq_preview_payload(params)
      resp = consumer_request_call(flint_url, authentication_keys(params_hash(request_params), params_hash(params))).post
      Rails.logger.info("Flint request has been sent with ID #{request_id} for account: #{Account.current.id}")
    else
      resp = orchestration_test_app_action_response(render_hash_data)
    end
    status = resp.status.between?(200, 299)
    render_test_app_response(resp.status, status)
  end

  def resolve_params_placeholder(params, render_hash_data, key)
    return if params[key].blank?
    params[key] = JSON.parse(resolve_test_params(render_hash_data, params[key].to_json))
  end

  def render_test_app_response(status_code, status = false, message = nil)
    respond_to do |format|
      format.json { render json: { success: status, status_code: status_code, message: message }.to_json }
    end
  end

  def app_action_response
    preview_code = params[:preview_code]
    preview_data = BaseRedis.get_key(preview_code)
    if preview_data.present?
      preview_data = JSON.load(preview_data)

      credential_type = preview_data.dig('authentication')&.dig('type')
      if preview_data.dig('authentication') && credential_type
        case credential_type
        when 'api_key'
          preview_data['authentication'].delete('value')
        when 'OAuth 2.0'
          preview_data['authentication'].delete('oauth_token')
        when 'basic_auth'
          preview_data['authentication'].delete('password')
        else
          preview_data
        end

      else
        preview_data
      end

      data = { data: preview_data, resp_code: "found".freeze }
      BaseRedis.remove_key(preview_code)
    else
      data = {resp_code: "not_found".freeze}
    end
    respond_to do |format|
      format.json { render json: data.to_json }
    end
  end

  def test_expr_action
    begin
      validate_expression = params[:validate]&.to_bool
      render_hash = construct_render_hash(params[:test_params])
      resolve_params(render_hash, params) unless validate_expression
      response = resolve_expression(params)
      status = validate_expression ? response.present? : response.key?('result')
    rescue Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => ex
      Rails.logger.info("Exception raised while liquid parsing - test_expr_action, error_message: #{ex.message}, error_class: #{ex.class}")
      response = {code: 2001}
      status = false
    end
    respond_to do |format|
      format.json { render json: {success: status, response: response }.to_json }
    end
  end

  def resolve_params(render_hash, params)
    if params[:eval_version].present? && params[:eval_version].eql?(Workflow::Constants::EVAL_VERSION)
      params['operand_values'] = resolve_expr_placeholders(render_hash, params)
    else
      params['exp_body'] = Liquid::Template.parse(params['exp_body']).render(render_hash)
    end
  end

  def resolve_expr_placeholders(render_hash, params)
    result = {}
    keys = params['exp_body'].scan(/{{(.*?)}}/)
    keys.each do |key|
      key1 = key.first
      result[key1] = Liquid::Template.parse("{{#{key1.to_s}}}").render(render_hash)
    end
    result
  end

  def reader_preview
    query = {}
    result = {}
    create_error(I18n.t('js_translations.workflow_lookup.condition_empty')) and return unless params[:all].present?
    filters = params[:all].values
    evaluate_type = params[:evaluate_type]
    filters.each do |filter_cond|
      filter_cond[:value] = CGI.unescapeHTML(filter_cond[:value]) if filter_cond[:value].present?
      query[filter_cond[:name]] = filter_cond[:value]&.to_s
    end
    if evaluate_type.eql?("assets")
      sort_order = parse_sort_order_param(params[:order_by], Asset::AssetConstants::DEFAULT_ORDER_TYPE)
      sort_by_column = parse_sort_by_param(%w[created_at updated_at], params[:sort_by])
      assets_scope = Account.current.config_items.where(query)
      assets_scope = assets_scope.order("#{sort_by_column} #{sort_order}")
      asset = assets_scope.first
      if asset
        if Account.current.itam_deprecated_cloud_actions? && asset.get_source_account_id.present?
          result_data = Asset::ConfigItemBlueprint.render_as_json(asset, view: :reader_result_with_source_account_id_view)
        else
          result_data = Asset::ConfigItemBlueprint.render_as_json(asset, view: :reader_result_view)
        end
        asset_fields([]).each do |a_f|
          result[a_f[:placeholder_value]] = result_data[a_f[:placeholder_name].to_s]
        end
      end
    elsif Account.current.itam_powered_from_device42? && Workflow::Evaluators::Helpers::CUSTOM_ITAM_READER_TYPE.include?(evaluate_type.to_sym)
      result = itam_entity_reader_preview(evaluate_type, query, params[:sort_by], params[:order_by])
    elsif evaluate_type.eql?("custom_objects")
      result = preview_co_data
    end
    respond_to do |format|
      format.json { render json: {data: result}.to_json }
    end
  end

  def itam_entity_reader_preview(evaluate_type, filter, sort_by, order_by)
    Va::Reader::ItamReaderPreviewService.call(entity_type:evaluate_type, filter_hash: filter, sort_by: sort_by, sort_order: order_by)
  end

  def collect_placeholders
    begin
      template = Liquid::Template.parse(params[:body])
      root_list = template.root.nodelist
      placeholders_list = root_list.each_with_object([]) do |value, arr|
        next unless value.is_a?(Liquid::Variable) || value.is_a?(Liquid::Assign)
        if value.is_a?(Liquid::Assign)
          assign_variable = value.instance_variable_get(:@from)
          if assign_variable.present? && assign_variable.is_a?(Liquid::Variable) && !assign_variable.name.match?('\[.*\]')
            arr << assign_variable.name.gsub(/[{}]/, '')
            var_value = assign_variable
          end
        end
        if value.is_a?(Liquid::Variable)
          arr << value.name unless value.name.match?('\[.*\]') && !value.name.match?('\[L\d+\.counter\]')
          var_value = value
        end
        var_value&.filters.each do |filter|
          arr << filter.last[0] if filter.last.present? && filter.last[0].scan(Liquid::QuotedString).blank? && !filter.last[0].match?(Liquid::NUMERIC_LITERAL)
        end
      end
      placeholders_list.push(params[:reader_placeholders]).flatten! if params.dig(:reader_placeholders)
    rescue Liquid::SyntaxError, Liquid::FilterNotFound, Liquid::StandardError => ex
      Rails.logger.error("Exception raised while liquid parsing - collect_placeholders, error_message: #{ex.message}, error_class: #{ex.class}")
      placeholders_list = []
    end
    respond_to do |format|
      format.json { render json: {placeholders: placeholders_list }.to_json }
    end
  end

  private

  # Subflow workflows for the parent workflow module (canvas-referenced ids). Task automators override to apply task_parent filter (Admin::TaskWorkflowsController).
  # +exclude_ids+ is +nil+ for non-draft (no catalog dedupe); draft passes existing catalog ids.
  def module_subflows_scope(ids, exclude_ids)
    scope = Account.current.workflows.where(
      id: ids,
      module_id: @workflow.module_id,
      workflow_type: Workflow::TYPES[:subflow]
    )
    scope = scope.where.not(id: exclude_ids) if exclude_ids.present?
    scope
  end

  # @subflows drives select options + subflows_meta in _select_subflow_modal (single ivar, no ERB changes).
  # Draft: active catalog (fetch_global/workspace) + canvas-referenced ids missing from that catalog.
  # Active/archive/inactive: only canvas-referenced subflows (same path); +else for any other non-draft status.
  def subflows_payload_for_parent_workflow_state
    ref_ids = collect_canvas_referenced_subflow_ids(@composite_workflow).map(&:to_i).uniq

    case @workflow.status
    when Workflow::STATES[:draft]
      lists = active_subflows_lists_from_fetch
      existing_ids = subflow_ids_already_in_lists(lists)
      add_subflow_hash_rows_for_ids(lists, ref_ids, existing_ids)
      lists
    else
      subflows_payload_from_canvas_referenced_ids_only(ref_ids)
    end
  end

  def subflows_payload_from_canvas_referenced_ids_only(ref_ids)
    lists = empty_subflows_lists_hash
    add_subflow_hash_rows_for_ids(lists, ref_ids, nil)
    lists
  end

  def empty_subflows_lists_hash
    lists = { global_workspace: [] }
    lists[:current_workspace] = [] if Workspace.current.display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    lists
  end

  def active_subflows_lists_from_fetch
    lists = {
      global_workspace: fetch_global_subflows.select(:id, :name, :description).map(&:attributes)
    }
    lists[:current_workspace] = fetch_workspace_subflows.select(:id, :name, :description).map(&:attributes) if Workspace.current.display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    lists
  end

  def subflow_ids_already_in_lists(lists)
    lists[:global_workspace].map { |h| h['id'].to_i } + Array(lists[:current_workspace]).map { |h| h['id'].to_i }
  end

  def add_subflow_hash_rows_for_ids(lists, ids, exclude_ids)
    return if ids.blank?

    scoped = module_subflows_scope(ids, exclude_ids)
    current_workspace_id = Workspace.current.display_id

    lists[:global_workspace].concat(
      scoped.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
            .select(:id, :name, :description)
    )

    return if current_workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID

    lists[:current_workspace] ||= []
    lists[:current_workspace].concat(
      scoped.where(workspace_id: current_workspace_id)
            .select(:id, :name, :description)
    )
  end

  def skip_load_workflow_filters?
    Account.current.er_subflows? && params.key?(:load_workflow_filters) && !ActiveModel::Type::Boolean.new.cast(params[:load_workflow_filters])
  end

  def common_filter_index(workflows)
    wf_filter = params['filter_term'].present?
    parent_list = []
    child_hash = {}
    wf_ids = workflows.map(&:id)
    workflows.each do |wf|
      if wf.child?
        wf_filter ? add_child_wf(wf, wf_ids, parent_list, child_hash) : child_hash[wf.parent_id] = wf
      else
        parent_list.push(wf)
      end
    end
    @workflows = []
    @workspace_workflows = {}
    parent_list.each do |workflow|
      @workflows << [workflow, child_hash[workflow.id]]
      @workspace_workflows[workflow.workspace_id] ||= []
      @workspace_workflows[workflow.workspace_id] << [workflow, child_hash[workflow.id]]
    end
    @workspace_workflows = @workspace_workflows.sort.to_h
  end

  def preview_co_data
    query = {}
    result = {}
    sort_order = parse_sort_order_param(params[:order_by], Itil::BusinessObject::BoConstants::DEFAULT_ORDER_TYPE)
    sort_by_column = parse_sort_by_param(%w[bo_created_at bo_updated_at], params[:sort_by])
    bo_id = params[:evaluate_on].to_i
    @lego_field_hash, field_hash, lego_entity, lego_entity_data = field_hash(bo_id)
    return nil unless lego_entity.present?
    params[:all].values.each do |condition|
      next unless condition[:name].in?(field_hash) # handle deleted field case
      if condition[:value].present? && field_hash[condition[:name]] == FIELD_TYPES[:number]
        query[condition[:name]] = condition[:value].to_i
      elsif condition[:nested_rules].present?
        nest = condition[:nested_rules]
        new_nest = Hash[ nest.keys.map(&:to_i).zip(nest.values) ]
        condition[:nested_rules] = new_nest
        query.merge!(filter_nested_query(condition, field_hash[condition[:name]], query))
      elsif condition[:value].present? && field_hash[condition[:name]].in?([FIELD_TYPES[:date], FIELD_TYPES[:date_time]])
        set_lego_query_context(condition, field_hash[condition[:name]])
        query.merge!(lego_query_for_date_and_date_time_field)
      else
        query[condition[:name]] = condition[:value]&.to_s
      end
    end
    change_reader_query(lego_entity_data, query)
    lego_record = Lego::LegoRecord.where(lego_entity, query, {'sort_field': sort_by_column, 'sort_order': sort_order})
    data = lego_record.data.present? ? lego_record.data.first.data : lego_record.data
    return result unless data.present?
    result_data = field_value(data, lego_entity_data, field_hash)
    reader_fields(bo_id).first.each do |a_f|
      result[a_f[:placeholder_value]] = result_data[a_f[:placeholder_name].to_sym]
    end
    result
  end

  def diable_workflow_edit?
    return unless @workflow.deleted
    flash[:error] = t('flash.workflow.edit_disabled')
    redirect_to resource_locator("admin_#{module_type}_automator", :index, id: @workflow, workspace_id: @workflow.workspace_id)
  end

  def common_params_hsh
    {
      op_types: Va::Constants::WF_OPERATOR_TYPES,
      op_list: Va::Constants.operator_list,
      is_rfc_enabled: current_account.portal_config?(:request_for_change),
      lookup_feature: lookup_feature,
      bo_in_grace_period: Account.current.in_bo_grace_period?,
      orchestration_feature: workflow_apps_feature,
      employee_onboarding_enabled: Account.current.features_included?(:employee_onboarding),
      employee_offboarding_enabled: Account.current.features_included?(:offboarding),
      timer_limit: Workflow::Constants::TIMER_LIMIT,
      max_timer_node_per_workflow: Workflow::Constants::MAX_TIMER_NODE_PER_WORKFLOW,
      workload_management_enabled: Account.current.workload_management_enabled?,
      esm_enhancements: true,
      system_trigger: Account.current.system_trigger_workflow_enabled?,
      system_trigger_constant: RuleEngine::Performer::SYSTEM_PERFORMER_LIST[:event_workflows],
      itam_deprecated_cloud_actions: Account.current.itam_deprecated_cloud_actions?
    }
  end

  def fetch_expression_operations
    flag_enabled = Account.current.er_wf_int_of_exp? || Account.current.er_wf_qw_msp?
    {
      functions: flag_enabled ? Va::Expression::Constants::EXPR_FUNCTIONS : Va::Expression::Constants::EXPR_FUNCTIONS.dup.except(:intOf) ,
      operators: Va::Expression::Constants::EXPR_OPERATIONS
    }
  end

  def mod_specific_nodes
    mod_specific_node = %w(event condition action)
    mod_specific_node.push('reader') if READER_NODE_MOD.include?(module_type) && @wf_params_hash[:lookup_feature] && !@wf_params_hash[:bo_in_grace_period]
    mod_specific_node.push('timer')
    return mod_specific_node unless ORC_PARSER_NODE_MOD.include?(module_type)
    mod_specific_node.push('orchestration') if @wf_params_hash[:orchestration_feature]
    mod_specific_node.push('parser')
    mod_specific_node.push('webrequest')
    mod_specific_node.push('expression')
    mod_specific_node.push('subflow') if Account.current.er_subflows? && @workflow_type != Workflow::Constants::SUBFLOW_TYPE
    mod_specific_node.push('loop_block') if Account.current.er_wf_loop_node?
    mod_specific_node
  end

  def set_current_account_as_tenant
    set_current_tenant(current_account)
  end

  def check_workflow_feature
    unless current_account.workflow_feature_enabled?
      access_denied and return 
    end
  end

  def check_business_object_feature
    access_denied and return unless current_account.business_object_enabled?
  end

  def validate_api_v1_deprecated_wf_feature
    access_denied and return unless current_account.api_v1_deprecated_wf_feature?
  end

  def fetch_global_subflows
    Account.current.workflows.where(status: Workflow::STATES[:active], module_id: @workflow.module_id, workflow_type: Workflow::TYPES[:subflow], workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  def fetch_workspace_subflows
    Workspace.current.send(:ws_all_workflows).where(status: Workflow::STATES[:active], module_id: @workflow.module_id, workflow_type: Workflow::TYPES[:subflow])
  end

  def all_scoper
    Workspace.current.all_workflows
  end

  def scoper
    scope_name = [:index, :check_name, :reorder, :reorder_list].include?(action) ? 'all_workflows' : 'ws_all_workflows'
      case @workflow_type
      when Workflow::Constants::SCHEDULED_WF_TYPE
        Workspace.current.safe_send(scope_name).all_scheduled_workflows.safe_send(module_scope_name).latest
      when Workflow::Constants::EVENT_BASED_WF_TYPE
        Workspace.current.safe_send(scope_name).all_event_workflows.safe_send(module_scope_name).latest
      when Workflow::Constants::SUBFLOW_TYPE
        Workspace.current.safe_send(scope_name).all_subflows.safe_send(module_scope_name).latest
      else
        Workspace.current.safe_send(scope_name).safe_send(module_scope_name).latest
      end
  end

  def module_scope_name
    return "#{@module_type}_workflows" if action_name.in?(%w(reorder reorder_list))
    controller_name.eql?('workflows') ? 'ticket_workflows' : controller_name
  end

  def module_type
    :ticket
  end

  def human_name
      (@workflow_type == Workflow::Constants::SCHEDULED_WF_TYPE) ? scheduled_wf_human_name : event_based_wf_human_name
  end

  def scheduled_wf_human_name
    'scheduled automator'.freeze
  end

  def event_based_wf_human_name
    'automator'.freeze
  end

  def reorder_redirect_url
    resource_locator('admin_automators', :index, workflow_type: Workflow::Constants::EVENT_BASED_WF_TYPE ) + "##{module_type}_automators"
  end

  def create_workflow
    if params[:workflow_type].to_i == Workflow::TYPES[:subflow]
      create_error(t('flash.workflow.subflow_creation_disabled')) and return unless Account.current.er_subflows? && current_account.subflows_feature?
      create_error(t('flash.workflow.subflow_creation_disabled')) and return if params.key?(:asset_type_id)
    end
    create_error(t('flash.workflow.for_loop_creation_disabled')) and return if Workflow::TYPES[:loop_block] == params[:workflow_type].to_i && !Account.current.er_wf_loop_node? && !current_account.loop_blocks_feature?
    @workflow = scoper.new
  end

  def validate_clone_workflow
    create_error(t('flash.workflow.subflow.disabled.clone')) if @composite_workflow.subflow? && !current_account.subflows_feature?
  end

  def validate_subflow_update
    create_error(t('flash.workflow.subflow.disabled.update')) if @workflow.subflow? && !current_account.subflows_feature?
  end

  def load_workflow
    assoc_name = 'ws_workflows'
    @workflow ||= Workspace.current.safe_send(assoc_name).find_by(id: workflow_id) || raise(ActiveRecord::RecordNotFound)
    @composite_workflow = Workflow::ModuleFactory.get_composite_workflow(@workflow)
    @workflow
  end

  def validate_workflow_edit
    # When a subflow is being published, the corresponding stitched workflows and the subflow should not be editanle
    # Here we are setting @edit_workflow_disabled to true to show non editable workflow edit page and sending error for other routes to block action
    non_editable_workflows = get_non_editable_workflows_from_redis
    return if non_editable_workflows.empty?
    workflows = non_editable_workflows.values.flatten
    return unless (@composite_workflow.subflow? && non_editable_workflows.key?(@workflow.id.to_s)) || workflows.include?(@workflow.id)
    @edit_workflow_disabled = true
    create_error(t('flash.workflow.workflow_edit_blocked')) unless [:show, :edit].include?(action_name.to_sym)
  end

  def validate_create_version
    err_msg = get_error_message
    return if err_msg.blank?
    error_hash = { status: false, message: err_msg }
    respond_to do |format|
      format.json do
        render json: error_hash, status: :bad_request
      end
    end
  end

  def validate_activation_request
    create_error(t('flash.workflow.subflow_activation_not_allowed')) and return if @composite_workflow.subflow?
    error_message = get_error_message
    unless error_message.empty?
      flash[:error] = error_message
      redirect_to resource_locator("admin_#{module_type}_automator", :index, id: @workflow, workspace_id: @workflow.workspace_id)
      return
    end
    unless @workflow.active?
      invalid = @workflow.scheduled? && invalid_event_configuration?(@workflow.main_event, @workflow)
      flash[:error] = t('admin.workflow.schedule_workflow_invalid_activation_request') if invalid
      create_error(t('admin.workflow.schedule_workflow_invalid_activation_request')) and return if invalid
    end
    validate_plan_action_invalid
  end

  def validate_plan_action_invalid
    plan_action_invalid = plan_action_invalid?(@workflow)
    create_error(plan_action_invalid) unless plan_action_invalid.empty?
  end

  def validate_workflow_publish
    create_error(t('admin.workflow.schedule_workflow_invalid_activation_request')) if @workflow.scheduled? && invalid_event_configuration?(@workflow.main_event, @workflow)
    validate_plan_action_invalid
  end

  def load_block
    # method to load event/fragment
    @block ||= @composite_workflow.find_block(stage_id)
  end

  def load_node
    # method to load condition/action
    @node ||= load_block.nodes.find_by(wf_node: wf_node)
  end

  def set_workflow_type
    return unless %w(index edit show activate_deactivate reorder reorder_list).include?(action_name)
      if @workflow.blank?
        @workflow_type = params[:workflow_type] || Workflow::Constants::EVENT_BASED_WF_TYPE
      else
        @composite_workflow ||= Workflow::ModuleFactory.get_composite_workflow(@workflow)
        @workflow_type = @composite_workflow.type
      end
  end

  def set_module_type
    m_type = params[:module_type]
    allowed_type = %w(ticket problem change release alert application_user)
    allowed_type.push('asset', 'task') if controller_name.eql?('workflows') && action_name.in?(%w(reorder reorder_list))
    raise ArgumentError.new("module_type #{params[:module_type]} is not allowed") if m_type.present? && !allowed_type.include?(m_type)
    @module_type = m_type.present? ? m_type : module_type.to_s
  end

  def wf_node
    params[:wf_node]
  end

  def stage_id
    params[:stage_id] || params[:wf_node]
  end

  def workflow_id
    params[:id]
  end

  def associated_ticket_actions
    if current_account.features_included?(:related_tickets)
      actions_hash = child_ticket_actions
      add_custom_actions actions_hash
      remove_actions_sch_wf(actions_hash) if @workflow.scheduled?
      actions_hash
    end
  end

  def associated_module
    { :problem => "ticket".freeze, :change => "problem".freeze, :release => "change".freeze }
  end

  def target_actions
      actions = { :ticket => [{ :name => 'ticket'.freeze ,:value => t('breadcrumb.ticket_singular') ,:privilege => true}]}
      actions[:ticket].push({ :name => 'associated_child_tickets'.freeze ,:value => t('admin.observer_rules.associated_child_tickets'),
          :privilege => true}) if current_account.features_included?(:related_tickets)
      actions[:ticket].push({name: 'associated_successor_tickets', value: t('breadcrumb.successor_tickets'), privilege: true}) if current_account.features_included?(:employee_onboarding)
      actions.update({
         :problem => [
          { :name => 'problem'.freeze ,:value => t('breadcrumb.problem_singular') ,:privilege => current_user.privilege?(:edit_problems) || current_user.privilege?(:manage_problems)},
          { :name => 'associated_tickets'.freeze ,:value => t('admin.observer_rules.associated_tickets'),:privilege => current_user.privilege?(:manage_tickets)}],
        :change => [
          { :name => 'change'.freeze ,:value => t('breadcrumb.change_singular') ,:privilege => current_user.privilege?(:edit_changes) || current_user.privilege?(:manage_changes)},
          { :name => 'associated_problems'.freeze ,:value => t('admin.observer_rules.associated_problems') ,:privilege => current_user.privilege?(:edit_problems) || current_user.privilege?(:manage_problems)},
          { :name => 'associated_tickets'.freeze ,:value => t('admin.observer_rules.associated_tickets') ,:privilege => current_user.privilege?(:manage_tickets)}],
        :release => [
          { :name => 'release'.freeze ,:value => t('breadcrumb.release_singular') ,:privilege => current_user.privilege?(:edit_releases) || current_user.privilege?(:manage_releases)},
          { :name => 'associated_changes'.freeze ,:value => t('admin.observer_rules.associated_changes') ,:privilege => current_user.privilege?(:edit_changes) || current_user.privilege?(:manage_changes)}]
          }) if Workspace.current.itil_enabled?
      actions.update({ asset: [{ name: 'asset'.freeze, value: t('breadcrumb.ci_assets_singular'), privilege: current_user.privilege?(:manage_ci) }] }) if current_account.features_included?(:cmdb)
      actions.update({ application_user: [{ name: 'application_user'.freeze, value: t('admin.workflow.application_user'), privilege: current_user.privilege?(:manage_ci) }] })
      actions
   end

   def associate_placeholders
      actions = {
        :ticket => [
          { :name => 'ticket'.freeze ,:value => t('breadcrumb.ticket_singular') },
          { :name => 'parent_change_ticket'.freeze ,:value => t('breadcrumb.change_singular')} 
         ],
        :problem => [
        { :name => 'problem'.freeze ,:value => t('breadcrumb.problem_singular') },
        { :name => 'parent_change_problem'.freeze ,:value => t('breadcrumb.change_singular') } 
        ],
        :change => [
          { :name => 'change'.freeze ,:value => t('breadcrumb.change_singular')}
        ],
        :associated_child_tickets => [
          { :name => 'associated_child_tickets'.freeze ,:value => t('breadcrumb.child_ticket_singular')},
          { :name => 'parent_child_ticket'.freeze ,:value => t('breadcrumb.parent_ticket_singular')}
        ],
        associated_successor_tickets: [
          { name: 'associated_predecessor_tickets'.freeze , value: t('js_translations.employee_onboarding.tabs_text.checklist_item_sidemodal.predecessor_ticket') },
          { name: 'associated_successor_tickets'.freeze , value: t('js_translations.employee_onboarding.tabs_text.checklist_item_sidemodal.successor_ticket') }
        ]
      }
   end

  def events_list
    event_hash = []
    self.send("#{module_type}_events_def").each do |event|
      next unless event.present?
      hsh = { name: event[0], domtype: event[2], choices: event[3], type: event[4] }
      hsh[:value] = if module_type.eql?(:change) && Itil::ChangeConstants::DEFAULT_EDITABLE_FIELDS.include?(event[0])
                      I18n.t('observer_events.renamed_default_field', field_name: Itil::ChangeField.change_fields_custom_labels[event[0]])
                    elsif module_type.eql?(:ticket) && Helpdesk::TicketField::CUSTOMIZABLE_DEFAULT_FIELDS.include?(event[0].to_s)
                      I18n.t('observer_events.renamed_default_field', field_name: Helpdesk::TicketField.customised_labels_for_default_fields[event[0]])
                    elsif event[1].eql?(:workspace_changed)
                      CustomTranslate.by_strategy("observer_events.workspace_changed", workspace_value: Workspace.current.name)
                    elsif event[0].eql?(:department_id_value)
                      event[1]
                    else
                      CustomTranslate.by_strategy("observer_events.#{event[1]}")
                    end
      hsh.update(event[5]) unless event[5].nil?
      event_hash.push(hsh)
    end
    add_custom_events event_hash
    event_hash
  end

  def filter_list
    filter_hash = {}
    safe_send("#{module_type}_filters_def", filter_hash)
    add_custom_filters filter_hash[module_type]
    remove_filters_sch_wf(filter_hash) if @workflow.scheduled?
    filter_hash
  end

  def reader_list
    reader_hash = {}
    safe_send("#{module_type}_readers_def", reader_hash)
    add_custom_fields_reader(reader_hash["#{module_type}_fields".to_sym], module_type) unless module_type == :asset || module_type == :application_user
    add_custom_fields_reader(reader_hash["#{task_parent_entity}_fields".to_sym], task_parent_entity) if module_type == :task
    add_user_custom_filters(reader_hash[:requester_fields], reader_hash[:requested_for_fields]) if module_type == :ticket || (module_type == :task && task_parent_entity == :ticket)
    reader_hash
  end

  def loop_block_def
    loop_block_hash = {}
    loop_block_hash[:associated_entities] = associated_entities
    loop_block_hash
  end

  def actions_list
    actions_hash = self.send("#{module_type}_actions_def")
    add_custom_actions actions_hash
    # freshrelease workflow actions are available for new gen pm only.
    add_fr_actions(actions_hash) if current_account.fr_pm_enabled? && (module_type == :ticket || module_type == :change)
    remove_actions_sch_wf(actions_hash) if @workflow.scheduled?
    actions_hash
  end

  def system_events_list
    system_events = []
    safe_send("#{module_type}_system_events_def").each do |event|
      next if event.blank?
      event[:value] = CustomTranslate.by_strategy("observer_events.#{module_type}_events.#{event[:name]}")
      system_events.push(event)
    end
    system_events
  end

  def clear_reorder_cache(objects)
    objects.each do |object|
      object.main_event.workflow_activate_dependencies if object.active?
    end
  end

  def validate_draft
    create_error(t('admin.workflow.node_delete_error')) unless @workflow.draft?
  end

  def lookup_feature
    current_account.business_object_enabled?
  end

  def workflow_apps_feature
    (current_account.workflow_apps? || current_account.workflow_orchestration?)
  end

  def validate_orchestration_apps
    if action.eql?(:activate_deactivate)
      status = params[:wf_base][:status]
      check_orch_app_installation and return if status.to_i == Workflow::STATES[:active]
    elsif action.eql?(:publish)
      check_orch_app_installation and return
    end
  end

  def check_orch_app_installation
    return unless non_installed_used_apps.present?
    flash[:error] = I18n.t('js_translations.workflows.activation_app_error', app_list: non_installed_used_apps.join(', '))
    redirect_to resource_locator("admin_#{module_type}_automator", :index, id: @workflow, workspace_id: @workflow.workspace_id)
  end

  def non_installed_used_apps
    @non_installed_used_apps ||= begin
       load_workflow
       orch_apps_obj = load_orchestration_apps
       orchestration_nodes = @workflow.nodes.where(wf_node: Workflow::WORKFLOW_CONSTANTS[:orchestration])
       app_list = []
       orchestration_nodes.map do |node|
         app_name = node.data[:app_name]
         app_list << orch_apps_obj.dig(:non_installed_apps, app_name, 'locale', 'texts', 'display_name') if orch_apps_obj[:non_installed_apps].present? && orch_apps_obj[:non_installed_apps].include?(app_name)
       end
       app_list.uniq
     end
  end

  def remove_actions_sch_wf(actions)
    actions.reject! { |action| action[:name] == :send_approval_mail }
    actions.each do |action|
      action[:choices].reject! { |choice| choice[0] == -2 } if [:send_email_to, :send_email_to_agent, :responder_id, :owner_id].include?(action[:name])
    end
  end

  def remove_event_pf_placeholder(placeholders)
    placeholders.each do |key, value|
      next unless %i(ticket change problem release associated_successor_tickets associated_predecessor_tickets).include?(key.to_sym)
      pluralized_key = %i(associated_successor_tickets associated_predecessor_tickets).include?(key.to_sym) ? :tickets : key.to_s.pluralize.to_sym
      value[pluralized_key].reject! { |choice| %w(event_performer_id event_performer_name event_performer_email).include?(choice[3]) }
    end
  end

  def remove_filters_sch_wf(filter_hash)
    filter_hash.each do |_mod, filters|
      filters.each do |filter|
        filter.dig(:choices).reject! { |choice| choice[0].eql?(Va::Action::EVENT_PERFORMER) } if %w(owner_id responder_id).include?(filter.dig(:name).to_s)
      end
    end
  end

  # rubocop:disable Style/GuardClause
  def wf_associated_actions
    if module_type == :ticket
      return associated_ticket_actions
    elsif Workspace.current.itil_enabled?
      return itil_module_actions(associated_module[module_type])
    else
      return nil
    end
  end
  # rubocop:enable Style/GuardClause

  def workspace_access?
    Workspace.current.global_workspace? && !current_user.ws_global_access?(:manage_dispatch_rules)
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless [:node_info].include?(action)
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
  end

  def missing_workspace?
    params[:workspace_id].blank?
  end

  def redirect_if_missing_workspace
    return redirect_to resource_locator("admin_automators", :index, workspace_id: Workspace.mode_based_workspace_id)
  end

  def reorder_redirection_conditions_met?
    controller_name.eql?('workflows') && params[:module_type].blank?
  end

  def redirect_for_reorder
    return redirect_to resource_locator("admin_automators", :index)
  end

  def pql_event_name
    'workflow'.freeze
  end

  def validate_delete_node_flow
    # Validation: Check if this is the last node in a special event (approval, orchestration, webrequest, timer) that should use delete_special_node
    return unless should_use_delete_special_node?
    special_type = Workflow::WfBase::SPECIAL_NODE_TYPES_BY_KEY[@block.additional_config[:type]] || 'invalid_type'
    Rails.logger.error("[WORKFLOW_FLOW_MISMATCH] Invalid execution of delete_node for last #{special_type} node - AccountID::#{Account.current.id}, Workflow::#{@workflow.id}, Node::#{@node.wf_node}")
  end

  def should_use_delete_special_node?
    # Check if this event is a hidden/special event (approval, orchestration, webrequest, timer)
    # and this is the last node in it - if so, should use delete_special_node instead of delete_node
    @block.invisible? &&
    @block.additional_config.dig(:type) &&
    @block.nodes.count == 1
  end

  # OSR gate, URL resolve/verify, and Flint preview URL (extracted to lower cognitive complexity of #test_app_action).
  # @return [String, nil] flint_url, or nil if a response was already rendered
  def webrequest_test_prepare_flint_url!(render_hash_data)
    osr_name =  params.dig(:osr_config, 'name')
    if osr_name && deleted_osr?(osr_name)
       render_test_app_response(306)
       return nil
    end
    begin
      params[:url] = resolve_test_params(render_hash_data, params[:url])
      raise InvalidUrlError, "Deprecated URL: #{url_to_check}" if Account.current.api_v1_deprecated_wf_feature? && Account.current.api_v1_restricted? && suggested_v2_url(params[:url])
      HttpRequestProxyForWf.new.verify_url(params[:url], false, false, osr_name.present?)
    rescue Exception => e
      unless osr_name && e.is_a?(IntegrationServices::Errors::ProhibitedDomainError)
        render_test_app_response(400, false, I18n.t('js_translations.wf_webrequest.invalid_url'))
        return nil
      end
    end
    flint_url = FLINT_WEB_REQ % {account_id: current_account.id }
    flint_url = "#{flint_url}?osr_name=#{osr_name}" if osr_name
    flint_url
  end

  def orchestration_test_app_action_response(render_hash_data)
    resolve_test_params(render_hash_data, params[:params])
    orch_config_type = ORCH_CONFIG_TYPES[params["orch_config_type"].to_i]
    params[:orch_configs] = resolve_test_params(render_hash_data, params[:orch_configs]) if orch_config_type.eql?('dynamic')
    # New Orchestration Node Flow for timeout issue .
    params[:source_type] = Va::Util::ATTR_MAP.invert[@module_type] if ORCH_NEW_FLOW_APPS_MAP[params['name']].present?

    hagrid_flag = HAGRID_AND_ORCH_FLOW_APPS_FLAG_MAP.dig(params['name'])
    hagrid_account_flag = hagrid_flag && Account.current.public_send("#{hagrid_flag}?")
    hagrid_only_flow_app = HAGRID_ONLY_FLOW_APPS.key?(params['name'])
    orch_flag = ORCH_NEW_FLOW_APPS_MAP.dig(params['name'])
    request_id = UUIDTools::UUID.timestamp_create.to_s

    payload = orch_preview_payload(params, request_id)
    if hagrid_account_flag || hagrid_only_flow_app
      hagrid_url = hagrid_orchestration_url_formation(params)
      Rails.logger.info("API is called for hagrid flow #{hagrid_url}")
      Workflow::OrchestrationProxy.new(url: hagrid_url, body: payload, request_id: request_id).call
    elsif orch_flag
      flint_url = orchestration_url_formation(params)
      Rails.logger.info("API is called for orchestration flow #{flint_url}")
      resp = consumer_request_call(flint_url, payload).post
      Rails.logger.info("Orchestration Response | Status: #{resp.status}, Body: #{resp.body}, Request ID: #{request_id}")
      resp
    else
      resp = request_client(MKP_WF_ACTION_URL, mkp_preview_payload(params).to_json).post
      Rails.logger.info("Orchestration Response | Status: #{resp.status}, Body: #{resp.body}, Request ID: #{request_id}")
      resp
    end
  end

  # Resolves one webrequest test param key; for :params uses JSON-mode Liquid like production.
  # @return [Boolean] false if invalid_json_format response was already rendered
  def resolve_webrequest_test_param!(render_hash_data, key)
    webrequest_body = key.eql?(:params)
    raw_before = params[key]
    params[key] = resolve_test_params(
      render_hash_data,
      params[key],
      false,
      webrequest_body ? { node_type: :web_request } : {}
    )
    return true unless webrequest_body && raw_before.is_a?(String) && raw_before.strip.present? && params[key].to_s.strip.blank?

    render_test_app_response(400, false, I18n.t('js_translations.execution_logs.invalid_json_format'))
    false
  end

  # After Liquid, coerce string params body to Hash; 400 on invalid JSON.
  # @return [Boolean] false if response already rendered
  def normalize_webrequest_test_params_json!
    return true unless params[:params].is_a?(String)

    if params[:params].blank?
      params[:params] = {}
      return true
    end

    begin
      params[:params] = JSON.parse(params[:params])
    rescue JSON::ParserError
      render_test_app_response(400, false, I18n.t('js_translations.execution_logs.invalid_json_format'))
      return false
    end
    true
  end
end
