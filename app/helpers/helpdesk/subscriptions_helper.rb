module Helpdesk::SubscriptionsHelper

  def unsubscribed_agent_list(subscriptions)
  	subscribed_users = subscriptions.map(&:user_id)
    agent_list = current_account.users.technicians.where.not(id:subscribed_users).where.not(id: current_user.id).
    select([:id, :name,User.last_name]).map { |au| [au.name,au.id] }
    if subscribed_users.exclude?(current_user.id)
      agent_list.insert(0, [current_user.name_with_suffix, current_user.id])
    end

    agent_list
  end
end
