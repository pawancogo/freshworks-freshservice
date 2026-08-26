#When an agent is added to a group, we will push him in the round robin redis.
module Helpdesk
  class AddAnAgentToRoundRobin < BaseWorker
      sidekiq_options queue: :add_agent_to_round_robin
     
      def perform(args)
          newrelic_begin_rescue(args) {
              account = Account.current
              user_id = args[:user_id]
              agent = account.agents.find_by(user_id: user_id)
              group_id = args[:group_id]
              add = args[:add]
              group = account.groups.round_robin_groups.find_by(id: group_id)
              group.add_or_remove_agent(user_id,add) if agent.available?
          }
      end

  end
end
