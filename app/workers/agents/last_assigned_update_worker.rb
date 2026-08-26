# frozen_string_literal: true

module Agents
  class LastAssignedUpdateWorker < BaseWorker
    sidekiq_options queue: :agent_availability_update, retry: 1

    def perform(args)
      user = Account.current.users.find_by(id: args[:user_id])
      ServiceObjects::UserWorkLoadConfig::UpdateWorkLoadConfig.new(user: user, module_name: args[:module_name], last_assigned_at: args[:last_assigned_at], skip_association_update: args[:skip_association_update]).call
    end
  end
end
