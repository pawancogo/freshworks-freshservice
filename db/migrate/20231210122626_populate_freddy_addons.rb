# frozen_string_literal: true
class PopulateFreddyAddons < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    ActiveRecord::Base.connection.execute('
        INSERT INTO subscription_addons
          (name, amount, renewal_period, addon_type, created_at, updated_at) VALUES
          ("Freddy Copilot", 29.0, 1, 2, NOW(), NOW()),
          ("Freddy Insights Beta", 0.0, 1, 2, NOW(), NOW()),
          ("Freddy", 0.0, 1, 1, NOW(), NOW())
      ')

    new_addons = Subscription::Addon.where(name: ['Freddy Copilot', 'Freddy Insights Beta', 'Freddy'])
    SubscriptionPlan.find_by_name("Pro").addons << new_addons
    SubscriptionPlan.find_by_name("Enterprise").addons << new_addons
  end

  def self.down
    new_addons = Subscription::Addon.where(name: ['Freddy Copilot', 'Freddy Insights Beta', 'Freddy'])
    Subscription::PlanAddon.where(["subscription_addon_id IN (?)", new_addons.map(&:id)]).destroy_all
    ActiveRecord::Base.connection.execute("DELETE FROM subscription_addons where name IN ('Freddy Copilot', 'Freddy Insights Beta', 'Freddy')")
  end

end


# soultion article gen privilege migration

# privilege = :solution_article_generator
# Account.current.roles.reload.each do |role|
#   if role.abilities.include?(privilege)
#     new_role = get_or_create_custom_role
#     role.user_roles.each do |user_role|
#       next if user_role.user.roles.ids.include?(new_role.id)
#       UserRole.new(scope: user_role.scope, group_id: user_role.group_id, user_id: user_role.user.id, workspace_id: user_role.workspace_id, role_id: new_role.id).save!
#     end
#   end
#   //change privilege set
#   role.save!
# end
#
# def get_or_create_custom_role
#   custom_role = Account.current.roles.where(name: 'custom_solution_article_generator').last
#   return  if custom_role.present?
#   Account.current.roles.build(
#     name: 'custom_solution_article_generator',
#     privilege_list: [],
#     description: "custom solution article generator",
#     default_role: false,
#     role_type: Role::ROLE_TYPES[:data]
#   ).save!
#   Account.current.roles.where(name: 'custom_solution_article_generator').last
# end


# Insights Role migration

# def get_or_create_custom_role
#   custom_role = Account.current.roles.where(name: 'custom_freddy_insights').last
#   return custom_role if custom_role.present?
#   Account.current.roles.build(
#     name: 'custom_freddy_insights',
#     privilege_list: [:freddy_insights],
#     description: "custom freddy insights role",
#     default_role: false,
#     role_type: Role::ROLE_TYPES[:data]
#   ).save!
#   Account.current.roles.where(name: 'custom_freddy_insights').last
# end
#
# Sharding.run_on_all_replicas do
#   AccountIterator.each(joins: :subscription, conditions: ["subscriptions.state IN (?)", ["active","trial"]]) do |account|
#     account.agents.find_in_batches(batch_size: 300) do |agent_batch|
#       agent_batch.each do |agent|
#         privileges = agent.user.workspace_privileges
#         next unless privileges.present?
#         fred_insights = privileges.select { |priv| priv.abilities.include?(:freddy_insights) }
#         next unless fred_insights.present?
#         custom_insight_role = get_or_create_custom_role
#         privileges.each do |priv|
#           UserRole.new(user_id: agent.user.id, workspace_id: priv.workspace.display_id, role_id: custom_insight_role.id).save! unless priv.workspace.display_id == 1
#           priv.save!
#         end
#       end
#     end
#
#     account.roles.where(role_type: Role::ROLE_TYPES[:admin]).each do |role|
#       next unless role.abilities.include?(:freddy_insights)
#       role.privilege_list = role.abilities - [:freddy_insights]
#       role.save!
#     end
#   end
# end
#
#
# def get_or_create_custom_role
#   custom_role = Account.current.roles.where(name: 'custom_freddy_insights').last
#   return custom_role if custom_role.present?
#   Account.current.roles.build(
#     name: 'custom_freddy_insights',
#     privilege_list: [:freddy_insights],
#     description: "custom freddy insights role",
#     default_role: false,
#     role_type: Role::ROLE_TYPES[:data]
#   ).save!
#   Account.current.roles.where(name: 'custom_freddy_insights').last
# end