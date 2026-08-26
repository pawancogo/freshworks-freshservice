# frozen_string_literal: true

class ServiceBot::Message::Default
  def initialize(input = {})
    @params = input[:params]
  end

  def call
    VirtualAgent::Metrics.new(type: metrics_action_id, params: @params, source: @params[:channel_type].downcase).call
  end

  private

  def metrics_action_id
    @params[:event] || @params.dig(:action_block, :action_id)
  end
end
