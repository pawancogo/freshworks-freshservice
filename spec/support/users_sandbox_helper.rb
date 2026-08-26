# frozen_string_literal: true

require "#{Rails.root}/spec/support/users_helper.rb"

module UsersSandboxHelper
  include UsersHelper
  ACTIONS = [:deleted, :modified, :added]

  def user_data
    user_data = {user: {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_user_data")
      if data.empty?
        user_data[:user].delete(action)
      else
        user_data[:user][action] = data
      end
    end
    user_data.merge!(@added_agent_list) unless @added_agent_list.empty?
    user_data
  end

  def user_conflict_hash
    user = Account.current.users.last
    return ["parent,user,#{user.id},name", "parent,user,#{user.id},string_uc02"]
  end

  def user_conflict_data
    user = Account.current.users.last
    return {} unless user
    user.name = Faker::Name.name
    user.save!
  end

  def added_user_data
    added_user_data = {}
    @added_agent_list = {agent: {added: {}}}
    3.times do
      user = add_test_agent(Account.current, {role: Account.current.roles.last.id})
      added_user_data.merge!({"#{user.id}.txt": Hash[user.attributes.except('account_id', 'created_at', 'updated_at',
                                                                            'perishable_token', 'last_request_at', 'persistence_token', 'last_login_at', 'current_login_at', 'last_login_ip',
                                                                            'current_login_ip', 'login_count', 'failed_login_count', 'last_seen_at', 'external_id', 'text_uc01')]})
      agent = user.agent
      @added_agent_list[:agent][:added].merge!({"#{agent.id}.txt": Hash[agent.attributes.except('account_id', 'created_at', 'updated_at')]})
    end
    added_user_data
  end

  def modified_user_data
    user = Account.current.users.last
    return {} unless user
    old_value = {name: user.name, privileges: user.privileges}
    user.name = Faker::Lorem.words(number: 1).join
    if old_value[:privileges].eql?(user.privileges)
      user.save ? {"#{user.id}.txt": {name: [old_value[:name] , user.name]}} : {}
    else
      user.save ? {"#{user.id}.txt": {name: [old_value[:name] , user.name], privileges: [old_value[:privileges] , user.privileges]}} : {}
    end
  end

  def deleted_user_data
    user = Account.current.users.where.not(email: Helpdesk::EMAIL[:sample_email]).last
    return {} unless user
    deleted_data = {"#{user.id}.txt": Hash[user.attributes.except('account_id', 'created_at', 'updated_at',
                                                                  'perishable_token', 'last_request_at', 'persistence_token', 'last_login_at', 'current_login_at', 'last_login_ip',
                                                                  'current_login_ip', 'login_count', 'failed_login_count', 'last_seen_at', 'external_id', 'text_uc01')]}
    user.destroy ? deleted_data : {}
  end
end
