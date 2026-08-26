# frozen_string_literal: true
module Task
  class TaskBulkActionsController < Task::ApplicationController
    include Itil::TaskBusinessRulesConcern

    skip_before_action :before_load_object, :load_object, :after_load_object, only: [:update_multiple, :delete_multiple]
    before_action :load_objects_for, only: [:update_multiple, :delete_multiple]
    before_action :bulk_actions_validation, only: [:update_multiple, :delete_multiple], if: :items_present?
    before_action :bulk_updates_sanitization, only: [:update_multiple], if: :items_present?
    before_action :validate_bulk_tasks_parent_br_rules, :validate_bulk_tasks_form_br_rules, only: [:update_multiple, :delete_multiple], if: :task_business_rules_enabled?

    def update_multiple
      failed_items_hash, failed_count = Task::UpdateMultiple.call(params[cname], @items, { unprivileged_ids: @unprivileged_ids })
      render_bulk_action_respone(failed_items_hash, failed_count)
    end

    def delete_multiple
      valid_task_ids, failed_items_hash, failed_count = perform_bulk_task_action
      enqueue_bg_bulk_action(valid_task_ids, { deleted: true }) if valid_task_ids.present?
      render_bulk_action_respone(failed_items_hash, failed_count)
    end

    private

    def load_parent_types
      @parent_types = @items.map(&:taskable_type).uniq
    end

    def bulk_actions_validation
      if action_name.eql?('update_multiple')
        load_parent_types
        if params[cname][:custom_fields].present?
          load_task_fields
          custom_field_names = @task_dropdown_fields.map { |field| field.name } if @task_dropdown_fields.present?
        end
        bulk_action_fields = Task::ApiTasksContants::BULK_UPDATE_PARAMS | [custom_fields: custom_field_names]
        params[cname].permit(*bulk_action_fields)
      elsif action_name.eql?('delete_multiple')
        params.require(:ids)
        params[cname] = { ids: @ids }
      end
      bulk_task_action_validation = Task::BulkActionsValidation.new(params[cname].merge(parent_types: @parent_types))
      render_errors(bulk_task_action_validation.errors, bulk_task_action_validation.error_options) unless bulk_task_action_validation.valid?(action)
    end

    def bulk_updates_sanitization
      params[cname].delete(:workspace_id) if params[cname][:workspace_id].present?
      bulk_action_delegator = Task::BulkActionsDelegator.new(params[cname], @items, @task_dropdown_fields)
      render_custom_errors(bulk_action_delegator) && return unless bulk_action_delegator.valid?
      ParamsHelper.assign_and_clean_params({ custom_fields: :custom_field }, params[cname])
    end

    def load_task_fields
      @task_dropdown_fields = @items.first.custom_form.select_custom_fields_by_type([:custom_dropdown]) if @parent_types.size == 1
    end

    def scoper
      preload_arr = [{taskable: :task_dependency}]
      current_account.itil_tasks.excluded_tasks.exclude_archived_ws.includes(*preload_arr).permissible(current_user)
    end

    def load_objects_for(items = scoper)
      @ids = params[:ids].is_a?(Array) ? params[:ids] : params[:ids].split(',').map(&:to_i)
      @items = items.where(display_id: @ids).select { |item| item.editable?(User.current.memoised_agent_group_ids) }
      @unprivileged_ids = @ids - @items.map(&:display_id)
    end

    def perform_bulk_task_action
      failed_tasks = BulkTaskFailureResponse.get_failed_items_hash(action, { unprivileged_ids: @unprivileged_ids })
      @items.each do |task|
        if Task::Service::TaskParentService.closed_parent?(task)
          parent_type = task.taskable_type.demodulize.downcase
          failed_tasks[:"closed_#{parent_type}"][:ids] << task.display_id
        elsif action_name.eql?('delete_multiple') && violates_ticket_tasks?(task)
          failed_tasks[:access_denied][:ids] << task.display_id
        end
      end
      failed_tkt_array = failed_tasks.map { |_k, v| v[:ids] }.flatten
      valid_ids = @items.map(&:display_id) - failed_tkt_array
      [valid_ids, failed_tasks, failed_tkt_array.size]
    end

    def enqueue_bg_bulk_action(valid_task_ids, task_params)
      SidekiqWorker.enqueue(
        Task::BulkTaskActions,
        task_ids: valid_task_ids,
        task_params: task_params,
        action: action_name
      )
    end

    def render_bulk_action_respone(failed_tasks = {}, failed_count = 0)
      # Add BR failed tasks (both parent-level and task-level) to the failed_tasks hash
      if @br_failed_tasks.present?
        failed_tasks[:violated_business_rules] = {
          ids: @br_failed_tasks.keys
        }
        failed_count += @br_failed_tasks.size
      end

      total_count = @ids.size
      @response_data = if failed_count == 0
        {
          success: true,
          status: 200
        }
      else
        {
          success: 'partial',
          total_count: total_count,
          success_count: total_count - failed_count,
          failed_count: failed_count,
          status: 207
        }
      end
      @response_data.merge!(BulkTaskFailureResponse.get_bulk_error_response(failed_tasks)) if failed_count > 0
      head :no_content and return if @response_data[:errors].blank? && action_name.eql?('delete_multiple')
      render '/response', status: @response_data.delete(:status)
    end

    def violates_ticket_tasks?(task)
      parent = Task::Service::TaskParentService.task_parent(task)
      parent.is_a?(Helpdesk::Ticket) && !privilege?(:manage_ticket_tasks, nil, options: { workspace_id: parent.workspace_id })
    end

    def validatable_workspace_id
      # changing it to nil, as ACL check need not be done for local transactional modules with global_workspace context.
      params[:workspace_id] = Workspace::GLOBAL_WORKSPACE_DISPLAY_ID if params[:workspace_id].to_s.eql?(Workspace::WORKSPACE_DISPLAY_ID_ZERO.to_s)
      (params[:workspace_id]&.to_s == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s) ? nil : params[:workspace_id]
    end

    def items_present?
      @items.present?
    end
  end
end
