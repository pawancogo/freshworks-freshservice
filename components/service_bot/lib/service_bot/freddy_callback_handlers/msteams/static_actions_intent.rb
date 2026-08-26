# frozen_string_literal: true
class ServiceBot::FreddyCallbackHandlers::Msteams::StaticActionsIntent
  def initialize(params:)
    @params = params
  end

  def call
    Account.current.msteams_v2_account? ? post_v2_static_actions : post_v1_static_actions
  end

  private

  def post_v2_static_actions
    ServiceBot::FreddyCallbackHandlers::Msteams::V2StaticActionsIntentHandler.new(params: @params).call
  end

  def post_v1_static_actions
    ServiceBot::FreddyCallbackHandlers::Msteams::V1StaticActionsIntentHandler.new(params: @params).call
  end

  def action
    @params[:responses].first[:intent_meta][:action].to_sym
  end
end
