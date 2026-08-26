# frozen_string_literal: true
# rubocop:disable all
class Workflow::Scheduled::BaseExecutor < BaseWorker
  include Workflow::Scheduled::ExecutionMethods
  include Va::TaskWfExecutionUtil
  include Workflow::FunctionalDataUtil
  include Concerns::WorkflowNodeLogging

  def perform(args)
    newrelic_begin_rescue(args) do
      begin
        Rails.logger.info("Printing WF_JID: #{Current.wf_jid.nil?}")
        RequestStore.store[:bulk_tag_update] = true
        current_workspace = current_account = Account.current
        workflow = current_account.workflows.find_by(id: args[:workflow_id])
        if workflow.workspace_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
          current_workspace = current_account.workspaces_from_cache_by_display_ids[workflow.workspace_id]&.make_current
          return unless ws_valid?(current_workspace, workflow)
        end
        ActsAsTenant.with_tenant current_account do
          # Load workflow and initial validations
          @performer = current_account.system_user_from_cache
          return unless wf_valid?(workflow)

          @main_event = workflow.main_event

          # Build Where Query - through Workflow::Scheduled::ConditionBuilderMethods
          cond_node = workflow.main_event.main_cond
          where_clause = cond_node.filter_query
          join_clause = cond_node.build_joins(where_clause, workflow.module_id)
          total_records_count = 0
          last_processed_id = nil
          last_processed_created_at = nil
          table = table_name(workflow.module_id)
          begin
            Sharding.run_on_replica do
              total_records_count = evaluate_on_list_count(current_workspace, workflow, where_clause, join_clause)
              log_message("scheduled_workflow_entity_props where_clause: #{where_clause}; join_clause: #{join_clause}; total_records_count: #{total_records_count}")
            end
          rescue Exception => e
            NewRelic::Agent.notice_error(e)
            total_records_count = evaluate_on_list_count(current_workspace, workflow)
            where_clause = join_clause = nil
            log_message("scheduled_workflow_count_query_error #{e.message}. where_clause: #{where_clause}; join_clause: #{join_clause}; bypassing query framework. new total_records_count: #{total_records_count}.", Logger::ERROR)
          end

          log_node_execution(node_type: :scheduled_workflow, workflow: workflow, action: ACTIONS[:SCHEDULED_WORKFLOW_BEGINS], data: { total_records_count: total_records_count }, event_id: @main_event.id)

          batch_count = 0
          loop do
            break if total_records_count <= 0 # Loop exit conditions - break when no records leftover
            start_time = Time.now.utc

            # Actual Execution
            bq = batch_query(table, last_processed_created_at, last_processed_id)
            log_message("scheduled_workflow_exec_iteration batch_query = #{bq.inspect}")
            evaluate_on_list_select(current_workspace, workflow, 0, BATCH_SIZE).where(where_clause).where(bq).joins(join_clause).each do |evaluate_on|
              execute_wf(evaluate_on)
              last_processed_id = evaluate_on.id
              last_processed_created_at = evaluate_on.created_at
            end
            total_records_count = total_records_count - BATCH_SIZE
            batch_count = batch_count + 1
            end_time = Time.now.utc
            log_message("scheduled_workflow_exec_iteration batch_count: #{batch_count}, remaining_records_count: #{total_records_count}, lapsed_time: #{end_time - start_time}")

            log_node_execution(node_type: :scheduled_workflow, workflow: workflow, action: ACTIONS[:SCHEDULED_WORKFLOW_ENDS], data: { start_time: start_time, end_time: end_time }, event_id: @main_event.id)
          end
          process_tag_callbacks(workflow)
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
        error_msg = "#{e}\nMessage - #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}"
        log_message("Exception while executing scheduled workflow base executor: \n #{error_msg}") # TODO need to change it as log error
        raise e
      ensure
        RequestStore.store[:bulk_tag_update] = false
        RequestStore.store[:wf_associated_journey_hash] = {}
      end
    end
  end

  private

  def batch_query(table, last_processed_created_at, last_processed_id)
    last_processed_created_at || return
    [
      "(#{table}.created_at < ?) OR (#{table}.created_at = ? AND #{table}.id < ?)",
      last_processed_created_at,
      last_processed_created_at,
      last_processed_id
    ]
  end

  def wf_valid?(workflow)
    unless workflow
      log_message('scheduled_workflow_deleted', Logger::ERROR)
      return false
    end
    unless workflow.active?
      log_message('scheduled_workflow_deactivated', Logger::ERROR)
      return false
    end
    unless feature_enabled?(workflow)
      log_message('scheduled_workflow_feature_disabled', Logger::ERROR)
      return false
    end
    if workflow.main_event.main_cond.blank?
      log_message('scheduled_workflow_main_condition_not_present', Logger::ERROR)
      return false
    end
    if @performer.blank?
      log_message('scheduled_workflow_performer_not_present', Logger::ERROR)
      return false
    end
    true
  end

  def ws_valid?(current_workspace, workflow)
    if workflow.workspace_id.blank?
      log_message('scheduled_workflow_workspace_id_blank', Logger::ERROR)
      return false
    end
    if current_workspace.blank?
      log_message('scheduled_workflow_invalid_workspace', Logger::ERROR)
      return false
    end
    if current_workspace.archived?
      log_message('scheduled_workflow_archived_workspace', Logger::ERROR)
      return false
    end
    true
  end

  def execute_wf(evaluate_on)
    set_thread_context(evaluate_on)
    @main_event.instance_variable_set('@triggered_event', {})

    # Scheduled workflows won't need to go through check_events method. Directly calling pass_through to start with execution directly.
    result = execute_workflow_event(@main_event, evaluate_on, @performer)
    if result.present? && result.instance_variable_get('@wf_action_executed') == true && (system_changes_present?(evaluate_on) || data_changed?(evaluate_on))
      # Save happens here.
      @error_obj = nil
      unless save_evaluate_on(evaluate_on)
        errors = @error_obj&.errors || evaluate_on.errors
        log_node_execution(node_type: :scheduled_workflow, workflow: @main_event.workflow, action: ACTIONS[:SCHEDULED_WORKFLOW_ERROR], status: HTTP::Status::INTERNAL, data: { error: errors }, event_id: @main_event.id)
        log_message("scheduled_workflow_exec_save_failed evaluate_on: #{evaluate_on.id} messages: #{errors.full_messages}", Logger::ERROR)
      else
        handle_post_execute_wf_actions(evaluate_on, @performer)
      end
    end
  rescue => e
    log_message("scheduled_workflow_exec_exception message: #{e.message} backtrace: #{e.backtrace}", Logger::ERROR)
  ensure
    RequestStore.store[:wf_associated_journey_hash] = {}
    clear_thread_context(evaluate_on)
  end

  # Common method for post-workflow execution actions
  # Override in subclasses for entity-specific behavior (e.g., IRP for tickets)
  def handle_post_execute_wf_actions(evaluate_on, performer)
    # Default: no-op. Subclasses can override for entity-specific logic
  end

  def execute_workflow_event(workflow_event, evaluate_on, performer)
    if Account.current.er_subflows?
      service = Workflow::WorkflowPassThroughService.new(
        flow_root: workflow_event,
        workflow: workflow_event.workflow,
        evaluate_on: evaluate_on,
        doer: performer
      )
      service.execute
    else
      workflow_event.safe_send(:pass_through, evaluate_on, performer)
    end
  end

  def data_changed?(rec)
    return true if rec.changed?
  end

  def system_changes_present?(rec)
    central_changes = rec.instance_variable_get('@central_changes')
    central_changes.present? && central_changes[:system_changes].present?
  end

  def evaluate_on_list_count(current_workspace, workflow, where_clause = nil, join_clause = nil)
    relation = evaluate_on_list(current_workspace, workflow).where(where_clause).joins(join_clause)
    return relation.count('id') unless Account.current&.er_wf_group_filter_fix?

    # MySQL 8 rejects COUNT queries combining DISTINCT + ORDER BY when ordered
    # columns are not part of the aggregate select list. Keep DISTINCT semantics
    # from evaluate_on_list, but remove ordering before counting.
    id_column = workflow.present? ? "#{table_name(workflow.module_id)}.id" : 'id'
    relation.reorder(nil).count(id_column)
  end

  # To fetch all the rows of base module table. Example select("helpdesk_tickets.*")
  def evaluate_on_list_select(current_workspace, workflow, offset, limit)
    select_clause = "#{table_name(workflow.module_id)}.*"
    evaluate_on_list(current_workspace, workflow, offset, limit).select(select_clause)
  end

  def scoper(current_context, association_name)
    current_context.is_a?(Workspace) ? current_context.safe_send(association_name) : Account.current.safe_send(association_name).exclude_archived_ws
  end

  def process_tag_callbacks(workflow)
    begin
      tag_names = collect_tag_names(workflow).uniq
      return if tag_names.blank?
      tags = Account.current.tags.where(name: tag_names)
      tags.each do |tag|
        tag.update(tag_uses_count: tag.tag_uses.size)
      end
    rescue => e
      Rails.logger.tagged('BulkTagUpdateFailure') { Rails.logger.error("Exception while updating tag during workflow execution for account:#{Account.current.id}, workflow: #{workflow.id} - #{e.message}") }
    end
  end

  def collect_tag_names(workflow)
    tag_names = []
    workflow.nodes.actions.find_in_batches(batch_size: 300) do |action_nodes|
      action_nodes.each do |node|
        tag_names += node.data[:actions].flat_map { |action| action[:value] if action[:name] == 'add_tag' || action[:name] == 'remove_tag' }
      end
    end
    tag_names
  end
end
# rubocop:enable all
