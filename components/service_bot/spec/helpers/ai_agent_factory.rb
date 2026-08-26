# frozen_string_literal: true

module AiAgentFactory
  def create_ai_agent(options = {})
    agent_id = options[:agent_id] || rand(1_000_000)
    AiAgent.create!({
      account_id: Account.current.id,
      agent_id: agent_id,
      name: options[:name] || "Test AI Agent #{agent_id}"
    }.merge(options.except(:account)))
  end

  def build_ai_agent(options = {})
    agent_id = options[:agent_id] || rand(1_000_000)
    AiAgent.new({
      account_id: Account.current.id,
      agent_id: agent_id,
      name: options[:name] || "Test AI Agent #{agent_id}"
    }.merge(options.except(:account)))
  end

  def create_ai_agent_channel_mapping(options = {})
    AiAgentChannelMapping.create!({
      account_id: Account.current.id,
      ai_agent_id: options[:ai_agent_id] || create_ai_agent.id,
      channel: options[:channel] || :support_portal,
      channel_instance_id: options[:channel_instance_id] || '1',
      status: options[:status] || :draft
    }.merge(options.except(:account)))
  end

  def build_ai_agent_channel_mapping(options = {})
    AiAgentChannelMapping.new({
      account_id: Account.current.id,
      ai_agent_id: options[:ai_agent_id] || create_ai_agent.id,
      channel: options[:channel] || :support_portal,
      channel_instance_id: options[:channel_instance_id] || '1',
      status: options[:status] || :draft
    }.merge(options.except(:account)))
  end
end

RSpec.configure do |config|
  config.include AiAgentFactory
end
