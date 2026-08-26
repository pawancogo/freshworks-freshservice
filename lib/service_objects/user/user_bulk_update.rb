# frozen_string_literal: true
module ServiceObjects
  module User
    class UserBulkUpdate < ApplicationService
      attr_reader :agents, :update_failed_ids, :params, :current_user

      def initialize(params, agents, current_user = nil)
        @params = params
        @agents = agents
        @current_user = current_user
        @update_failed_ids = []
      end

      def call
        validation_result = validate_bulk_update
        return validation_result unless validation_result[:success]

        perform_bulk_update
        success({ update_failed_ids: update_failed_ids })
      end

      private

      def validate_bulk_update
        # Validate parameters
        validator = AgentsBulkActionsValidation.new(params)
        return failure(validator) if validator.invalid?

        # Validate delegator
        delegator = AgentsBulkActionsDelegator.new(params)
        return failure(delegator) if delegator.invalid?

        # Validate agent privilege if work schedule or load configs are present
        if work_schedule_or_workload_configs_present?
          privilege_delegator = AgentPrivilegeDelegator.new(params, current_user)
          return failure(privilege_delegator) if privilege_delegator.invalid?
        end

        success
      end

      def work_schedule_or_workload_configs_present?
        params.key?(:work_schedule_id) || params.key?(:workload_configs)
      end

      def failure(object)
        { success: false, item: object }
      end

      def success(object = nil)
        { success: true, item: object }
      end

      def perform_bulk_update
        user_params = params.except(:ids)

        if workload_configs_update?(user_params)
          update_users_with_workload_configs(user_params)
        else
          update_users(user_params)
        end
      end

      def workload_configs_update?(user_params)
        user_params.key?(:workload_configs)
      end

      def update_users_with_workload_configs(user_params)
        workload_config = extract_load_config(user_params[:workload_configs])
        return unless workload_config

        @agents.each do |agent|
          update_user_workload_config(agent, workload_config)
        end
      end

      def update_users(user_params)
        @agents.each do |agent|
          update_user(agent, user_params)
        end
      end

      def extract_load_config(workload_configs)
        return nil unless workload_configs.is_a?(Array) && workload_configs.any?

        config = workload_configs.first

        {
          module_name: config[:module_name],
          load_limit: config[:load_limit]
        }
      end

      def update_user_workload_config(agent, workload_config)
        result = ServiceObjects::UserWorkLoadConfig::UpdateWorkLoadConfig.new(
          user: agent.user,
          module_name: workload_config[:module_name],
          load_limit: workload_config[:load_limit]
        ).call

        update_failed_ids << agent.user_id unless result
      end

      def update_user(agent, user_params)
        result = UserUpdateService.new(
          user_params: user_params,
          user_id: agent.user_id
          ).call

        update_failed_ids << agent.user_id unless result
      end
    end
  end
end
