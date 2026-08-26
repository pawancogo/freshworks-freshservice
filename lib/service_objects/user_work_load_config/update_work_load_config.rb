# frozen_string_literal: true
module ServiceObjects
  module UserWorkLoadConfig
    class UpdateWorkLoadConfig
      attr_reader :user, :module_name, :load_limit, :last_assigned_at, :skip_association_update

      def initialize(user: , module_name: , load_limit: nil, last_assigned_at: nil, skip_association_update: false)
        @user = user
        @module_name = module_name
        @load_limit = load_limit
        @last_assigned_at = last_assigned_at
        @skip_association_update = skip_association_update
      end

      def call
        update_load_configs
      end

      private

      def update_load_configs
        user_module_load_config = user.workload_configs.find_or_initialize_by(module_name: module_name)
        user_module_load_config.skip_association_update = skip_association_update
        update_params = {}
        update_params[:load_limit] = load_limit if load_limit.present?
        update_params[:last_assigned_at] = last_assigned_at if last_assigned_at.present?
        update_params[:module_name] = module_name || user_module_load_config.module_name
        user_module_load_config.update!(update_params)
      end
    end
  end
end
