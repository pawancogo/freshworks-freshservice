# frozen_string_literal: true

require "#{Rails.root}/spec/support/users_helper.rb"

module AgentsSandboxHelper
  include UsersHelper
  ACTIONS = [:deleted, :modified]

  def agent_data
    agent_data = {agent: {deleted: {}, modified: {}, added: {}}}
     ACTIONS.each do |action|
      data = send("#{action}_agent_data")
      if data.empty?
        agent_data[:agent].delete(action)
      else
        agent_data[:agent][action] = data
      end
    end
    agent_data
  end

  def added_agent_data
    added_agent_data = {}
    3.times do
       user = add_test_agent(Account.current, {role: Account.current.roles.last.id})
       agent = user.agent
       added_agent_data.merge!({"#{agent.id}.txt": Hash[agent.attributes.except("account_id", "created_at", "updated_at")]})
    end
    added_agent_data
  end

  def modified_agent_data
    agent = Account.current.agents.order(created_at: :asc).first
    return {} unless agent
    old_value = {occasional: agent.occasional, scopes: agent.scopes}
    agent.toggle(:occasional)
    if old_value[:scopes].eql?(agent.scopes)
      agent.save ? {"#{agent.id}.txt": {occasional: [old_value[:occasional] , agent.occasional]}} : {}
    else
      agent.save ? {"#{agent.id}.txt": {occasional: [old_value[:occasional] , agent.occasional], scopes: [old_value[:scopes], agent.scopes]}} : {}
    end
  end

  def deleted_agent_data
    user = Account.current.users.where(email: Helpdesk::EMAIL[:sample_email]).last
    agent = Account.current.agents.where.not(user_id: user.id).order(created_at: :asc).first
    return {} unless agent
    deleted_data = {"#{agent.id}.txt": Hash[agent.attributes.except("account_id", "created_at", "updated_at")]}
    agent.destroy ? deleted_data : {}
  end
end
