# frozen_string_literal: true
module WorkflowService
  class ApiAutomatorController < WorkflowService::ApplicationController
    include WorkflowService::ApiControllerUtils
    include Admin::WorkflowsHelper

    skip_before_action :load_object, only: [:settings, :update_settings]
    before_action :validate_feature, :set_current_account_as_tenant
    skip_before_action :load_object, only: WorkflowService::Constants::LOAD_OBJECT_EXCEPT
    before_action :validate_params, :sanitize_params, only: [:update, :restore]
    before_action :validate_subflow_restore, only: [:restore], if: -> { Account.current.er_subflows? }
    before_action :sanitize_restore_params, only: [:restore], if: -> { Account.current.er_subflows? }
    before_action :validate_filter_params, only: [:index, :filtered_index, :trash_index, :referenced_workflows]
    before_action :validate_clone_request, only: :clone
    before_action :validate_subflow_delete, only: :update, if: -> { Account.current.er_subflows? && params[:deleted] }
    before_action :validate_threshold, only: [:bulk_restore, :bulk_delete_forever]
    before_action :validate_bulk_restore, only: [:bulk_restore], if: -> { Account.current.er_subflows? }
    before_action :validate_non_blocking_approval_feature, only: [:settings, :update_settings]

=begin
  @param [Integer] workspace_id ; ex: 1
  @param [Integer] module_id ; ex: 2
  @param [String] workflow_type ; ex: ['event', 'schedule']
  @return [Hash] paginated workflows with global workflows count added in meta
=end
    def index
      super
      render_view(WorkflowBlueprint, @items, HTTP::Status::OK, { view: :private_api, root: :workflows, meta: construct_meta })
    end

    def trash_index
      index
    end

=begin
  @param [Integer] workspace_id ; ex: 1
  @param [Integer] module_id ; ex: 2
  @param [String] filter ; ex: '{ workflow_type: 0, last_updated_user_id: 12 }'
  @param [String] search_term ; ex: 'test workflow'
  @return [Hash] paginated filtered workflows with meta
=end
    def filtered_index
      filter = JSON(params[:filter]) || {}
      search_term = JSON(params[:search_term]) if params[:search_term]
      search_result = WorkflowService::Filter::ElasticSearch.new({
        search_term: search_term,
        filter: filter,
        per_page: per_page,
        page: page
      }).fetch_workflows
      @items = format_results(search_result)
      render_view(WorkflowBlueprint, @items, HTTP::Status::OK, { view: :private_api, root: :workflows, meta: construct_meta })
    end

=begin
  @param [Integer] workspace_id ; ex: 1
  @param [Integer] module_id ; ex: 2
  @param [Hash] cname ; ex: {
    name: 'test workflow',
    description: 'test workflow description',
    position: 1,
    status: 1,
    updated_at: '2024-06-07T13:35:07Z'
  }
  @return [Hash] workflow enity object
=end
    def update
      render_custom_errors(@item) and return unless @item.update(permitted_params)
      render_view(WorkflowBlueprint, @item, HTTP::Status::OK, { view: :private_api, root: :workflow })
    end

=begin
  @param [Integer] workspace_id ; ex: 1
  @param [Integer] module_id ; ex: 2
  @param [Hash] cname ; ex: {
    name: 'test workflow',
    description: 'test workflow description',
    asset_type_id: 1
  }
  @return [Hash] cloned workflow enity object
=end
    def clone
      cloned_workflow = build_clone_workflow(@item, params[cname])
      render_custom_errors(@item) and return unless cloned_workflow.save
      render_view(WorkflowBlueprint, cloned_workflow, HTTP::Status::OK, { view: :private_api, root: :workflow })
    end

    def restore
      @item.safe_send(:set_api_name)
      render_custom_errors(@item) and return unless @item.update(permitted_params)
      render_view(WorkflowBlueprint, @item, HTTP::Status::OK, { view: :private_api, root: :workflow })
    end

    def delete_forever
      @item.destroy
      head :no_content
    end

    def bulk_restore
      SidekiqWorker.enqueue(WorkflowService::RestoreWorkflow, {
        wf_ids: params[cname][:workflows],
        account_id: current_account.id,
        workspace_id: params[:workspace_id],
        current_user_id: User.current.id,
        client_ip: Thread.current[:client_ip],
        acts_as_tenant: true
      })
      head :no_content
    end

    def bulk_delete_forever
      SidekiqWorker.enqueue(WorkflowService::DestroyWorkflow, {
        wf_ids: params[:ids],
        account_id: current_account.id,
        action: :perform_destroy_with_ids,
        workspace_id: params[:workspace_id],
        current_user_id: User.current.id,
        client_ip: Thread.current[:client_ip],
        acts_as_tenant: true
      })
      head :no_content
    end

    def empty_trash
      SidekiqWorker.enqueue(WorkflowService::DestroyWorkflow, {
        account_id: current_account.id,
        action: :perform_destroy_all,
        workspace_id: params[:workspace_id],
        current_user_id: User.current.id,
        client_ip: Thread.current[:client_ip],
        acts_as_tenant: true
      })
      head :no_content
    end

    def admin_module
      true
    end

=begin
  This method returns the workflow settings. The workflow settings is at the account level and not at the workspace level.
  Currently the only workflow setting available is non_blocking_approval
=end
    def settings
      render_data({ workflow_settings: { non_blocking_approval: Account.current.er_nonblocking_approvals? || false } })
    end

=begin
  This method updates the workflow settings
  Example:
  {
    "workflow_settings": {
       "non_blocking_approval": true
    }
  }
=end
    def update_settings
      params[cname].permit(:non_blocking_approval)
      if params[cname][:non_blocking_approval]
        Account.current.enable_er_nonblocking_approvals!
      else
        Account.current.clear_er_nonblocking_approvals!
      end
      head :no_content
    end

=begin
  @param [Integer] id ; ex: 1 (subflow/workflow id)
  @param [String] sort_by ; ex: 'last_updated'
  @param [String] order_type ; ex: 'asc'
  @param [Integer] page ; ex: 2
  @return [Hash] paginated workflows that reference the given subflow
=end
    def referenced_workflows
      @items = fetch_referenced_workflows
      render_view(WorkflowBlueprint, @items, HTTP::Status::OK, { view: :referenced_workflows, root: :workflows, meta: construct_referenced_workflows_meta })
    end

    private

    def scoper
      fetch_workflows
    end

    # Strong parameters for workflow update/restore actions
    # Permits core workflow attributes only (nested models have separate endpoints)
    def permitted_params
      params[cname].permit(
        :name,
        :description,
        :status,
        :parent_id,
        :position,
        :additional_config,
        :workflow_type,
        :deleted
      )
    end

    def fetch_workflows(workspace: Workspace.current)
      workspace_type_scope_name = Workflow::Constants::WORKFLOW_TYPE_SCOPER_MAPPING[workflow_type]
      workflows = begin
        if workspace_type_scope_name.present?  # for single entity operation workspace_type will not be available
          workspace.ws_all_workflows.safe_send(workspace_type_scope_name).safe_send(module_scope_name).latest
        elsif module_type.present?
          workspace.ws_all_workflows.safe_send(module_scope_name).latest
        else  # for endpoints without module_id and workspace_id
          workspace.ws_all_workflows.latest
        end
      end
      return workflows.deleted_workflows.exclude_loop_workflows.reorder(nil).order(updated_at: :desc) if only_deleted?
      workflows.exclude_deleted
    end

=begin
    overridden method from api_application_controller
=end
    def paginate_items(items)
      add_total_entries(items.count)
      super(items)
    end

    def add_total_entries(total_items_count)
      response.headers['X-Total-Count'] = total_items_count.to_s
    end

=begin
    Format the search results based on filtering from search service/ database
=end
    def format_results(search_result)
      return paginate_items(search_result[:data]) if search_result[:search_from].eql?(:db_search)
      add_total_entries(search_result[:count])
      search_result[:data]
    end

    def construct_meta
      meta = {}
      meta[:total_entries] = response.headers['X-Total-Count']
      add_global_workspace_entries(meta)
      meta[:per_page] = per_page
      meta[:page] = page
      meta
    end

    def add_global_workspace_entries(meta)
      meta[:total_global_workflow_entries] = fetch_workflows(workspace: Account.current.global_workspace_from_cache).exclude_child_workflows.count.to_s if %i(index trash_index).include?(action.to_sym) && !Workspace.current.global?
    end

    def construct_referenced_workflows_meta
      meta = {}
      meta[:total_entries] = @total_referenced_workflows_count.to_s
      meta[:per_page] = per_page
      meta[:page] = page
      meta
    end

    def validate_params
      additional_param = { workspace_id: params[:workspace_id].to_i, module_id: params[:module_id].to_i }
      validator = WorkflowService::WorkflowValidation.new(params[cname].merge(additional_param), @item)
      render_custom_errors(validator, true) and return unless validator.valid?(action.to_sym)
    end

    def sanitize_params
      params[cname].delete(:token)
      params[cname].delete(:module_id)
      sanitize_soft_delete_params
      super
    end

    def sanitize_soft_delete_params
      return unless soft_delete_condition
      params[cname][:status] = Workflow::STATES[:inactive] if @item.active? && !@item.archive?
      params[cname][:parent_id] = nil
      @item.api_name = nil
    end

    def sanitize_restore_params
      return unless @item.subflow?
      params[cname][:status] = Workflow::STATES[:draft] if @item.inactive?
    end

    def validate_subflow_restore
      return unless @item.subflow?
      validator = SubflowRestoreValidation.new([@item])
      return if validator.valid?
      render_custom_errors(validator, true)
    end

    def soft_delete_condition
      action.to_sym.eql?(:update) && params[cname][:deleted] && !@item.deleted
    end

    def validate_subflow_delete
      workflow = Workspace.current.send(:ws_workflows).find_by(id:params[:id])
      return unless workflow.workflow_type.eql?(Workflow::TYPES[:subflow])
      referenced_workflow_ids = get_referenced_workflow_ids(workflow.id)
      workflows_count = Account.current.workflows.where(id: referenced_workflow_ids).where.not(status: Workflow::STATES[:archive]).count
      render_request_error(:dependency_not_cleared, 409) if workflows_count > 0
    end

    def validate_filter_params
      permitted_params = case action.to_sym
                         when :referenced_workflows
                           WorkflowService::Constants::PERMITTED_PARAMS + [:sort_by, :order_type]
                         else
                           WorkflowService::Constants::PERMITTED_PARAMS
      end
      super(permitted_params)
      return if performed?

      filtered_index_validation
      return if performed?

      validate_reference_workflow_filter
    end

    def filtered_index_validation
      return unless action.to_sym.eql?(:filtered_index)
      validator = WorkflowService::WorkflowFilterValidation.new(JSON params[:filter])
      return if validator.valid?

      render_custom_errors(validator, true)
      return
    end

    def validate_reference_workflow_filter
      return unless action.to_sym.eql?(:referenced_workflows)

      validator = WorkflowService::ReferencedWorkflowsFilterValidation.new(params)
      return if validator.valid?

      render_custom_errors(validator, true)
      return
    end

    def module_type
      @module_type ||= Workflow::WF_MODULES_LIST_INVERTED[params[:module_id].to_i]
    end

    def module_scope_name
      "#{module_type}_workflows"
    end

    # workflow_type will be available only for [index, filtered_index]
    def workflow_type
      params[:workflow_type]
    end

    def only_deleted?
      WorkflowService::Constants::DELETE_ACTIONS.include?(action.to_sym)
    end

    def load_objects(items = scoper)
      association = (workflow_type == 'schedule' || only_deleted?) ? [:child_workflow, :main_event] : %i(child_workflow)
      super(items.exclude_child_workflows.includes(association))
    end

    def set_current_account_as_tenant
      ActsAsTenant.current_tenant = Account.current
    end

    def validate_threshold
      ids = params[:ids] || params[cname][:workflows]
      return if ids.is_a?(Array) && ids.count <= 100

      @response_data = { success: false, message: 'maximum allowed is 100 IDs per request' }
      render '/response', status: :bad_request
    end

    def validate_bulk_restore
      ids = params[:ids] || params[cname][:workflows]
      validator = SubflowRestoreValidation.new(Account.current.all_subflows.where(id: ids))
      return if validator.valid?
      render_custom_errors(validator, true)
    end

    def validate_feature
      render_request_error(:require_feature, HTTP::Status::UNAUTHORIZED, feature: :workflow_feature) unless current_account.workflow_feature_enabled?
    end

    def validate_non_blocking_approval_feature
      render_request_error(:access_denied, 403) unless current_account.er_workflow_settings?
    end

    def validate_clone_request
      return if params[cname][:name].present? && !workflow_exists?(params[cname][:name])
      @item.errors.add(:workflow, I18n.t('admin.workflow.name_taken'))
      render_custom_errors(@item)
    end

    # override permissible method to check if the user have access to workspaces other than global workspace
    def permissible(workspace_id, permissible_workspace_ids)
      return super unless %i(index filtered_index trash_index).include?(action)
      (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
    end

    def fetch_referenced_workflows
      referenced_workflow_ids = fetch_referenced_workflow_ids(@item.id)
      return paginate_empty_result if referenced_workflow_ids.empty?

      apply_pagination_and_filtering(referenced_workflow_ids)
    end

    def build_order_clause
      sort_by = params[:sort_by].to_s.strip.presence || WorkflowService::Constants::DEFAULT_SORT_BY_FIELD
      order_type = params[:order_type].to_s.strip.presence || WorkflowService::Constants::DEFAULT_ORDER_TYPE

      order_type = order_type.downcase

      sort_by = WorkflowService::Constants::DEFAULT_SORT_BY_FIELD unless WorkflowService::Constants::ALLOWED_SORT_BY_FIELDS.include?(sort_by)
      order_type = WorkflowService::Constants::DEFAULT_ORDER_TYPE unless %w[asc desc].include?(order_type)

      sort_column = case sort_by
                    when 'last_updated'
                      :updated_at
                    when 'workspace_id'
                      :workspace_id
                    when 'name'
                      :name
                    when 'status'
                      :status
                    else
                      :updated_at
      end

      { sort_column => order_type.to_sym }
    end

    def apply_pagination_and_filtering(workflow_ids)
      # workflow_ids may include archived workflows; count only non-archived workflows using the exclude archive scope
      @total_referenced_workflows_count = Account.current.all_workflows.where(id: workflow_ids).count

      if @total_referenced_workflows_count.zero?
        add_total_entries(0)
        return Workflow::WfBase.none
      else
        add_total_entries(@total_referenced_workflows_count)
      end
      get_filtered_workflows(workflow_ids)
    end

    def get_filtered_workflows(filtered_workflow_ids)
      offset = (page - 1) * per_page
      Account.current.all_workflows
        .where(id: filtered_workflow_ids)
        .includes(:child_workflow)
        .reorder(nil)
        .order(build_order_clause)
        .limit(per_page)
        .offset(offset)
    end

    def paginate_empty_result
      @total_referenced_workflows_count = 0
      add_total_entries(0)
      Workflow::WfBase.none
    end
  end
end
