# frozen_string_literal: true

class ServiceBot::Actions::HooksPayloadFactory
  # params : payload received for app_mention event, message received event.
  def initialize(params:, template: nil, template_params: {})
    @params = params
    @template = template
    @template_params = template_params
  end

  def delete_payload
    {
      channel_id: channel_id,
      slack_response_url: slack_response_url,
      is_markdown: false,
      body: {
        delete_original: true
      }
    }
  end

  def update_in_thread_payload
    {
      channel_id: channel_id,
      slack_response_url: slack_response_url,
      is_markdown: false,
      body: {
        thread_ts: parent_thread_id,
        replace_original: true
      }.merge(block_kit)
    }
  end

  def update_payload
    {
      channel_id: channel_id,
      slack_response_url: slack_response_url,
      is_markdown: false,
      body: {
        replace_original: true
      }.merge(block_kit)
    }
  end

  # can be used when invoking class does not have slack response structure context to get channel_id, slack_response_url
  def update_payload_constructed_from_params
    {
      channel_id: @params[:channel_id],
      slack_response_url: @params[:slack_response_url],
      is_markdown: false,
      body: {
        replace_original: true
      }.merge(block_kit)
    }
  end

  def update_payload_constructed_for_teams_from_params
    {
      "is_markdown": false,
      "body": { realm.upcase => block_kit },
      "realm": realm,
      "view_id": view,
      "user_email": @params[:user_email]
    }
  end

  private

  def parent_thread_id
    parent_thread_id_in_actions || private_metadata['parent_thread_id']
  end

  def parent_thread_id_in_actions
    action_value.present? ? JSON.parse(action_value.first['value'])['parent_thread_id'] : nil
  end

  def channel_id
    @params['client']['channel_id']
  end

  def action_value
    @params.dig('action_block', 'payload', 'actions')
  end

  def slack_response_url
    @params.dig('action_block', 'payload', 'responseUrl') || private_metadata['response_url']
  end

  def private_metadata
    JSON.parse(@params.dig('action_block', 'payload', 'view', 'privateMetadata')) || {}
  end

  def realm
    @params[:channel_type]
  end

  def view
    @params[:performer_action_reply_to_id]
  end

  def block_kit
    SlackBlockKitBuilder.render(params: @template_params, template: @template)
  end
end
