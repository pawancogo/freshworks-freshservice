# frozen_string_literal: true

class Channel::ChannelAgentsController < ChannelController

  skip_before_action :load_object, only: [:list_agents]

  def index 
    load_objects apply_filter
    render_view(AgentBlueprint, @items, 200, {view: :basic, root: :agents})
  end

  def list_agents
    @items = scoper.select { |agent| JSON.parse(params[:user_ids]).include?(agent.user_id) }
    render_view(AgentBlueprint, @items, 200, {view: :basic_email_info})
  end

  private

  def force_jwt_auth_except_actions
    %i[index]
  end

  def scoper
    current_account.agents_from_cache
  end

  def validate_filter_params
    super([:active])
  end

  def apply_filter
    if params[:active].eql?("false")
      return current_account.deactivated_agents_from_cache
    end
    scoper
  end

end

