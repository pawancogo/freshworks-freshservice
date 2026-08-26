# frozen_string_literal: true

module Workflow
  class SubflowPublish < BaseWorker
    sidekiq_options queue: :subflow_publish, retry: 0
    include Admin::WorkflowsHelper

    def perform(args)
      Rails.logger.info "Workflow::SubflowPublish Args - #{args.inspect}"
      set_current_scope_values(args)
      subflow_id = args[:subflow_id]
      @subflow = Account.current.workflows.find(subflow_id)
      @controller_name = controller_name
      @failed_workflows = []
      @succeeded_workflows = []
      update_dependencies
      send_publish_email
      remove_non_editable_workflow_in_redis(@subflow.id)
    end

    private

    def set_current_scope_values(args)
      set_current_user args
      set_current_ws args
      ActsAsTenant.current_tenant = Account.current
    end

    def controller_name
      case @subflow.module_id
      when 1
        'ticket_automators'
      when 2
        'problem_automators'
      when 3
        'change_automators'
      when 4
        'release_automators'
      when 5
        'asset_automators'
      when 6
        'task_automators'
      when 7
        'alert_automators'
      when 8
        'application_user_automators'
      else
        'ticket_automators'
      end
    end

    def get_workflow_hash(publish_status)
      return { name: @workflow.name, url: "https://#{Account.current.full_domain}/ws/#{@workflow.workspace_id}/admin/#{@controller_name}/#{@workflow.id}" } if @cloned_workflow.nil? || !publish_status
      { name: @cloned_workflow.name, url: "https://#{Account.current.full_domain}/ws/#{@cloned_workflow.workspace_id}/admin/#{@controller_name}/#{@cloned_workflow.id}" }
    end

    def update_dependencies
      fetch_referenced_workflow_ids(@subflow.parent_id).each do |workflow_id|
        @workflow = Account.current.workflows.find(workflow_id)
        next if @workflow.status == Workflow::STATES[:archive]
        @cloned_workflow = nil
        @composite_workflow = Workflow::ModuleFactory.get_composite_workflow(@workflow)
        @workflow_type = @composite_workflow.type
        trial = 0
        succeeded = false
        while !succeeded && trial < 3
          succeeded = safe_send("process_#{Workflow::STATES_INVERTED[@workflow.status]}_workflow".to_sym)
          trial += 1
        end
        succeeded ? @succeeded_workflows << get_workflow_hash(succeeded) : @failed_workflows << get_workflow_hash(succeeded)
      end
    end

    def publish_workflow
      Rails.logger.info 'Publishing cloned workflow'
      @cloned_workflow.api_name = @workflow.api_name
      @cloned_workflow.status = (@workflow.status == Workflow::STATES[:active]) ? Workflow::STATES[:active] : Workflow::STATES[:inactive]
      @cloned_workflow.position = @workflow.position
      @cloned_workflow.deleted = @workflow.deleted
      @cloned_workflow.account_id = Account.current.id
    end

    def log_errors(exception)
      error_msg = "#{exception}\nMessage - #{exception.message}\nBacktrace -\n#{exception.backtrace[0...10].join("\n")}"
      NewRelic::Agent.notice_error(exception, {description: "Error while process subflow publish for workflow #{@workflow}\nError Message - #{error_msg}"})

      Rails.logger.info("Workflow publish for subflow exception: #{@workflow.id}} message: #{exception.message}")
    end

    def process_active_workflow
      Rails.logger.info "Processing active workflow with id #{@workflow.id} for subflow publish"
      begin
        process_workflow
      rescue => e
        log_errors(e)
        return false
      end
      true
    end

    def update_cloned_workflow
      @cloned_workflow.parent_id = @workflow.id
      @cloned_workflow.save!
    end

    def save_data
      ActiveRecord::Base.transaction do
        @workflow.update!({status: Workflow::STATES[:archive], position: nil, api_name: "#{@workflow.name}_#{Time.now.utc.to_i}",
                           name: @workflow.name.concat(" - old #{Time.now.utc.to_fs(:db)}")})
        @cloned_workflow.save!
        update_child_workflow
        update_cloned_workflow
      end
    end

    def process_workflow
      @workflow.instance_variable_set(:@dont_audit_draft, true)
      @cloned_workflow = clone_workflow_data(Account.current.workflows, @workflow, @subflow.id, @subflow.parent_id, false)
      @cloned_workflow.instance_variable_set(:@exclude_draft, true)
      @cloned_workflow.instance_variable_set(:@update_loop_properties, true)
      publish_workflow
      save_data
    end

    def process_inactive_workflow
      Rails.logger.info "Processing inactive workflow with id #{@workflow.id} for subflow publish"
      begin
        process_workflow
      rescue => e
        log_errors(e)
        return false
      end
      true
    end

    def update_child_workflow
      Rails.logger.info "Updating parent id as #{@cloned_workflow.id} for draft workflow with id #{@workflow.id}"
      child_workflow = @workflow.child_workflow
      return if child_workflow.blank?
      child_workflow.parent_id = @cloned_workflow.id
      child_workflow.save!
    end

    # Updates subflow nodes in the draft workflow and any subflows inside the loop block workflows for subflow publishing.
    # Returns true on success, false on error.
    def process_draft_workflow
      subflow_range = Workflow::WORKFLOW_CONSTANTS[:subflow]
      loop_block_range = Workflow::WORKFLOW_CONSTANTS[:loop_block]
      Rails.logger.info "Processing #{Workflow::STATES_INVERTED[@workflow.status]} workflow with id #{@workflow.id} for subflow publish"

      begin
        ActiveRecord::Base.transaction do
        update_subflow_nodes(@workflow.nodes.where(wf_node: subflow_range))
        @workflow.nodes.where(wf_node: loop_block_range).each do |node|
          loop_workflow = Account.current.workflows.find(node.node_mapping.subflow_id)
          update_subflow_nodes(loop_workflow.nodes.where(wf_node: subflow_range))
        end
      end
      rescue => e
        log_errors(e)
        return false
      end
      true
    end

    def update_subflow_nodes(nodes)
      nodes.each do |node|
        node_mapping = node.node_mapping
        if node_mapping.subflow_id == @subflow.parent_id
          node_mapping.subflow_id = @subflow.id
          node_mapping.save
        end
      end
    end

    def send_publish_email
      user = User.current
      UserNotifier.send_with_sidekiq(:subflow_publish_notifier, Account.current, {
        to_email: user.email,
        language: user.language,
        subflow_name: @subflow.name,
        published_workflows: @succeeded_workflows,
        failed_workflows: @failed_workflows
      })
    end
  end
end
