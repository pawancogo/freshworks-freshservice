# frozen_string_literal: true

class ServiceBot::Actions::SlackPermalink
  def initialize(params:)
    @params = params
  end

  def call
    permalink
  end

  private

  def permalink
    http_call.body['permalink'] rescue nil
  end

  def http_call
    # https://confluence.freshworks.com/display/PLAT/Slack+API+Wrapper  - Thread API
    VirtualAgent::FreshchannelProxy.new(
      request_method: :get,
      url: query_url,
      params: query_params,
      headers: channel_headers,
      handler_type: :channels
    ).call
  end

  def link_params
    @params.dig(:link_params) || private_metadata
  end

  def private_metadata
    JSON.parse(@params.dig(:action_block, :payload, :view, :privateMetadata) || {}).with_indifferent_access
  end

  def query_url
    @_query_url ||= "#{SERVICE_BOT_CONFIG[:freshchannel][:host]}/api/v2/slack-proxy/channels/#{link_params[:channel_id]}/get-permalink"
  end

  def query_params
    @_query_params ||= { external_group_id: link_params[:external_group_id], ts: link_params[:ts] }
  end

  def channel_headers
    {
      'authorization' => SERVICE_BOT_CONFIG[:slack][:authorization],
      'Content-Type' => 'application/json'
    }
  end
end
