# frozen_string_literal: true
module ExperienceHelper
  def ms_teams_tab_fetch(account, channel_id, user)
    {
      "event": 'INTERACTION',
      "app_users": [{
                      "profile": {
                        "profile_unique_id": user.email,
                        "external_user_id": 'aae8c58c-d88d-4b77-b99e-69cbda4bd9fd'
                      },
                      "user_id": '7839866231327276468',
                      "email": user.email
                    }],
      "client": { "account_id": account.id, "channel_id": channel_id, "organisation_id": '460350611790661229' },
      "channel_type": 'MS_TEAMS',
      "action_block": {
        "payload_type": 'tab/fetch',
        "scope": 'group',
        "action_id": 'invoke',
        "payload": {
          "name": 'tab/fetch',
          "type": 'invoke',
          "channelId": 'msteams',
          "value": {
            "tabContext": {
              "tabEntityId": 'settingsTab'
            }
          }
        }
      },
      "version": 'channel',
      "id": 'msteams'
    }
  end

  def add_channels_headers
    user_name = AppConfig[:freshchannel][:username]
    password = AppConfig[:freshchannel][:password]
    request.headers['Authorization'] = "Basic #{Base64.strict_encode64("#{user_name}:#{password}")}"
    request.headers['Content-Type'] = 'application/json'
  end

  def post_message(payload)
    add_channels_headers
    post :create, params: payload, format: :json
    response
  end

  def post_message_without_auth(payload)
    post :create, params: payload, format: :json
    response
  end
end
