# frozen_string_literal: true

class ServiceBot::Channel::AgentsController < ServiceBot::ApplicationController
  include ServiceBotConcern
  include ServiceBot::PaginationConcern

  def index
    @response_data = channel_response(payload: agents_json)
    render '/response', status: :ok
  end

  def show
    @response_data = channel_response(payload: agent_json)
    render '/response', status: :ok
  end

  private

  def agents_json
    AgentBlueprint.render_as_hash(paginate_items(agents), view: :service_bot, root: :agents)
  end

  def agent_json
    AgentBlueprint.render_as_hash(agent, view: :service_bot, root: :agent)
  end

  def scoper
    current_account.agents_from_cache
  end

  # loaded with associations inorder to avoid n+1 query
  def agents
    current_account.agents.includes(:user, :agent_groups, :groups)
  end

  def agent
    scoper.find { |agent| agent.user_id.eql?(params[:id].to_i) } || (raise ActiveRecord::RecordNotFound)
  end
end
