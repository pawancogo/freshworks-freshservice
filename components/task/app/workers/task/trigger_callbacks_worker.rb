# frozen_string_literal: true
module Task
  class TriggerCallbacksWorker < BaseWorker
    attr_accessor :args, :task

    sidekiq_options queue: :task_callbacks

    def perform(job_args)
      job_args.deep_symbolize_keys!
      @args = job_args
      @task = Account.current.itil_tasks.unscope(where: :deleted).find_by(id: @args[:task_id])
      User.find_by(id: @args[:current_user]).make_current if @args[:current_user]
      Rails.logger.info("Task ID - #{@args[:task_id]} is blank for account #{Account.current.id}") and return if @task.blank?
      @task.instance_variable_set(:@model_changes, @args[:model_changes] || {})
      @task.addtogoogle = @args[:add_to_google]
      # trigger_create_callbacks, trigger_update_callbacks
      @task.send("trigger_#{@args[:current_action]}_callbacks", {zendesk_import: @args[:zendesk_import]})
    end
  end
end
