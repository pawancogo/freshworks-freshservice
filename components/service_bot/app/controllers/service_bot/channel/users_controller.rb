# frozen_string_literal: true

class ServiceBot::Channel::UsersController < ServiceBot::ApplicationController
  include ServiceBotConcern
  def me
    @response_data = channel_response(payload: user_json)
    render '/response', status: :ok
  end

  private

  def user_json
    UserBlueprint.render_as_hash(user, view: :me)
  end

  def user
    current_account.users.active(true).find_by!(email: params[:email])
  end

  def allowed_features
    return [:virtual_agent, :fr_project]
  end
end
