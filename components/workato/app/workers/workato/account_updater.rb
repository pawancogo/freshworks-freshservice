# frozen_string_literal: true

module Workato
  class AccountUpdater < BaseWorker
    include Constants

    sidekiq_options queue: :workato, retry: 3

    def self.enqueue(args = {})
      SidekiqWorker.enqueue(self, args)
    end

    def perform(args)
      Rails.logger.info "Workato::AccountUpdater::args:: #{args}"
      send(args[:action], args)
    end

    private

    def plan_update(args)
      renewal_period = args[:operation].eql?('removal') ? 0 : args[:renewal_period]
      plan_id = workato_plan(renewal_period)
      args[:task_usage_data] = client.task_usage
      result = client.update_tenant(plan_update_params(plan_id, args))
      plan_updated = result.present? && result[:plan_id]&.eql?(plan_id)
      notify_auto_recharge(args, result) if args[:one_time]
      Rails.logger.info 'Tenant Not Present' and return if (result['message']).eql?('Not found')
      raise 'Plan Not Updated' if !args[:one_time] && !plan_updated
      client.post_plan_update(args)
    end

    def tenant_update(args)
      tenant = client.fetch_tenant
      return unless tenant.present? && tenant[:id].present?
      client.update_tenant(update_params(args))
      raise "Account Not Updated: Exception: #{client.error}" if client.error.present?
    end

    def notify_auto_recharge(args, result)
      config = Account.current.addon_configurations.connector_app_config.first
      return if config.blank?
      if result.present? && result[:task_limit].present? && result[:task_limit] > args[:task_usage_data][:task_limit]
        config.on_recharge_success(args[:quantity])
      else
        tasks_remaining = remaining_task_count(args[:task_usage_data])
        config.on_recharge_failure(args[:quantity], tasks_remaining, nil)
      end
    end

    def client
      @client ||= Workato::Client.new
    end

    def workato_plan(period)
      Workato::WORKATO_CONFIG[:plans][period]
    end

    def plan_update_params(plan_id, args)
      params = {}
      params.merge!(plan_id: plan_id) unless args[:one_time]
      params.merge!(limit_param(args) => updated_limit(args)) if args[:quantity].present?

      adjustment = determine_recurring_plan_adjustment(args[:task_usage_data]) if !args[:one_time]

      params[:task_limit_adjustment] = adjustment if adjustment.present?
      params.merge!(billing_start_date: args[:start_date]) if args[:start_date].present?
      params
    end

    def limit_param(args)
      args[:one_time] ? :task_limit_adjustment : :custom_task_limit
    end

    def get_base_limit(args)
      args[:one_time] ? Workato::Constants::ADDON_BASE_COUNT[:non_recurring] : Workato::Constants::ADDON_BASE_COUNT[:recurring]
    end

    def updated_limit(args)
      limit = args[:quantity].to_i * get_base_limit(args)
      limit += args[:task_usage_data][:task_limit_adjustment] if args[:one_time] && args.dig(:task_usage_data, :task_limit_adjustment)
      limit
    end

    def determine_recurring_plan_adjustment(task_data)
      current_adjustment = task_data[:task_limit_adjustment]
      # If the old plan is 'freshworks_trial', add the trial plan task bonus (500 tasks) to the current adjustment
      (task_data[:plan_id] == 'freshworks_trial') ? current_adjustment.to_i + Workato::Constants::TRIAL_PLAN_FREE_TASKS_COUNT : current_adjustment
    end

    def remaining_task_count(task_usage)
      [task_usage[:task_limit] - task_usage[:task_count], 0].max
    end

    def update_params(args)
      params = {}
      if args[:frame_origin].present?
        params[:origin_url] = (ORIGIN_ALLOWED_LIST + [args[:frame_origin]]).join(',')
        params[:frame_ancestors] = (ANCESTOR_ALLOWED_LIST + [args[:frame_origin]]).join(',')
      end
      params[:name] = client.tenant_name if args[:update_tenant_name]
      params
    end
  end
end
