#When an agent turns off his availability from round robin or logsout
#We will remove him from all round robin groups. This worker does that
module Helpdesk
  class ToggleAgentFromAllGroups < BaseWorker
      sidekiq_options queue: :toggle_agent_from_all_roundrobin_groups
     
      def perform(args)
          newrelic_begin_rescue(args) {
              account = Account.current
              user_id = args[:user_id]
              agent = account.agents.find_by(user_id: user_id)
              add = args[:add_to_rr_redis].nil? ? agent.available? : args[:add_to_rr_redis]
              #add_to_rr_redis will be present only in case of logout
              agent.update_column(:active_since, Time.now.utc) if args.key?(:add_to_rr_redis) and add == false
              agent.agent_groups.where(observer: false).includes(:group).each do |agent_group|
                group = agent_group.group
                group.add_or_remove_agent(user_id, add) if group.round_robin_enabled?
              end
          }
      end

  end
end