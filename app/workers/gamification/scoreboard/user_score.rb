module Gamification
  module Scoreboard
    class UserScore < BaseWorker

      sidekiq_options queue: :gamification

      def perform(args)
        args.symbolize_keys!
        id, account_id = args[:id], Account.current.id
        user = User.find_by(id: id, account_id: account_id)
        return if user.customer?
        agentscore_context = user.agent
        agentscore_context = agentscore_context.workspace_privileges.find_by(workspace_id: args[:workspace_id])
        return if agentscore_context.blank?
        agentscore_context.points_incrby(args[:score].to_i)
        agentscore_context.save! if agentscore_context.agent_points_changed?
      end
    end
  end
end
