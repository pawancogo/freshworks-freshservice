# frozen_string_literal: true

class ServiceBot::Actions::SlackConversation
  def initialize(params:)
    @params = params
  end

  def call
    http_call.body.with_indifferent_access
  end

  private

  LIMIT = 20
  def http_call
    # https://confluence.freshworks.com/display/PLAT/Slack+API+Wrapper  - Thread API
    VirtualAgent::FreshchannelProxy.new(
      request_method: :get,
      url: query_url,
      params: query_params,
      headers: channel_headers,
      handler_type: :channels).call
  end

  def query_url
    @_query_url ||= "#{SERVICE_BOT_CONFIG[:freshchannel][:host]}/api/v2/slack-proxy/channels/#{channel_id}/conversation-replies"
  end

  def query_params
    {
      external_group_id: slack_channel_id,
      ts: parent_message_ts,
      oldest: start_time_ts,
      limit: LIMIT,
      inclusive: true
    }
  end

  def slack_channel_id
    @params.dig(:action_block, :payload, :channel, :id)
  end

  def channel_id
    @params.dig(:client, :channel_id)
  end

  def parent_message_ts
    @params.dig(:action_block, :payload, :message, :threadTs)
  end

  def start_time_ts
    @params.dig(:action_block, :payload, :message, :ts)
  end

  def channel_headers
    {
      'authorization' => SERVICE_BOT_CONFIG[:slack][:authorization],
      'Content-Type' => 'application/json'
    }
  end
end
