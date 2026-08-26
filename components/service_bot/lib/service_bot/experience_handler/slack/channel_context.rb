# frozen_string_literal: true
module ServiceBot::ExperienceHandler::Slack::ChannelContext
  def channel_context
    {
      channel_type: 'slack',
      channel_thread_id: preserved_context['parent_thread_id'],
      realm_workspace_id: @params.dig(:client, :channel_unique_id),
      group_id: preserved_context['group_id'],
      user_email: user_email
    }
  end

  def user_email
    @params['app_users'].first['profile']['profile_unique_id']
  end

  def preserved_context
    @_preserved_context ||= JSON.parse(@params['action_block']['payload']['actions'].first['value'])
  end

  def get_video_call_link
    return unless Account.current.mee_agent_live_handover?
    handover_config = Config.agent_handover_links&.config || {}
    channel = channel_context[:channel_type].upcase.to_sym
    handover_config.dig(channel, :agent_live_link)
  end

  def get_video_link_text
    return unless Account.current.mee_agent_live_handover?
    handover_config = Config.agent_handover_links&.config || {}
    channel = channel_context[:channel_type].upcase.to_sym
    handover_config.dig(channel, :video_link_text)
  end
end
