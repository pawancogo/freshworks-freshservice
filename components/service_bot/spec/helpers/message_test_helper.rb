# frozen_string_literal: true
module ServiceBot::MessageTestHelper
  def channels_request(account, channel_id, event, application, user)
    {
      'channel_type': 'SLACK',
      'id': 'slack',
      'app_users': [{
        'profile': {
          'profile_unique_id': user.email
        }
      }],
      'client': {
        'account_id': account.id,
        'account_domain': account.full_domain,
        'channel_id': channel_id,
        'application_id': application.id
      },
      'event': event,
      'message': {
        'content': {
          'type': 'TEXT',
          'text': 'Hello',
          'markdown_text': 'hello'
        }
      },
      'metadata': {
        'source': 'DM'
      }
    }
  end

  def app_mention_event_request(account:, channel_id:, user:)
    {
      "channel_message_id": '1628239154.000200',
      "group_id": 7839866231326582371,
      "bundle": {
          "type": 'None'
      },
      "actor_user": {
          "role": 1,
          "user_id": 7839866231326643084,
          "profile": {
              "is_bot": false,
              "name": 'gnanasuriyan.gnanaoli',
              "external_user_id": 'U029VB1PUSF',
              "profile_id": 7839866231326643004,
              "is_oauth_done": 1,
              "profile_unique_id": user.email,
              "bot": false
          }
      },
      "event": 'APP_MENTION',
      "channel_type": 'SLACK',
      "client": {
          "name": 'surya-freshmrr-service-bot-staging',
          "account_domain": 'surya-servicebot-staging-aug-2.freshmrr.com',
          "account_cname": '',
          "channel_unique_id": 'T029NCQJDAA',
          "owner_application_id": 3,
          "account_id": account.id,
          "channel_id": channel_id,
          "org_id": 342181577263614195,
          "application_id": 15
      },
      "request_id": '9cf73eec-8702-49ac-a566-fc2b5d2589e9',
      "metadata": {
          "requestTag": '9cf73eec-8702-49ac-a566-fc2b5d2589e9'
      },
      "message": {
          "representative_type": 'HUMAN',
          "values": {},
          "content": {
              "text": '<@U02AJQXTMPA> printer issues',
              "type": 'TEXT'
          }
      },
      "received_at": 1628239155216,
      "version": 'channel',
      "id": 'slack'
    }
  end

  def teams_callback(account:, user:, event: 'WORKSPACE_APP_CONNECTED')
    {
      'event': event,
      'region': 'US',
      'channel_type': 'MS_TEAMS',
      'client' => {
        'application_id': 3,
        'account_id': account.id,
        'channel_id' => 345983475,
        'owner_application_id': 2,
        'org_id': 11113,
        'channel_unique_id' => 'T010TRRQELV',
        'account_domain': account.full_domain,
      },
      'request_id': '8fc054e3-efb5-4213-b64d-22b44c849f90',
      'app_users': [
        {
          'user_id': 1,
          'role': 'Agent',
          'profile': {
            'profile_id': 1,
            'first_name': 'Chris',
            'last_name': 'Blesson',
            'profile_unique_id': user&.email || 'test1234@yopmail.com',
            'external_user_id': 'String',
            'is_bot': false,
          },
        },
      ],
      'received_at': 1572525443278,
    }
  end

  def event_request(user:, event:, scope:, channel_id: nil)
    {"channel_message_id":'1628239154.000200', "group_id":7839866231326582371, "actor_user":{"role":1, "user_id":7839866231326643084, "profile":{"is_bot":false, "name":'gnanasuriyan.gnanaoli', "external_user_id":'U029VB1PUSF', "profile_id":7839866231326643004, "is_oauth_done":1, "profile_unique_id": user.email, "bot":false}}, "event":event || 'APP_MENTION', "channel_type":'SLACK', "client":{"name":'surya-freshmrr-service-bot-staging', "account_domain":'surya-servicebot-staging-aug-2.freshmrr.com', "account_cname":'', "channel_unique_id":'T029NCQJDAA', "owner_application_id":3, "account_id":@account.make_current.id, "channel_id":channel_id || 345983475 , "org_id":342181577263614195, "application_id":15}, "request_id":'9cf73eec-8702-49ac-a566-fc2b5d2589e9', "metadata":{"requestTag":'9cf73eec-8702-49ac-a566-fc2b5d2589e9', "source": scope || nil}, "message":{"representative_type":'HUMAN', "values":{}, "content":{"text":'<@U02AJQXTMPA> printer issues', "type":'TEXT', "markdown_text":'VPN Issues <FC_OTHER_BOT"U3UOTHERBOT>'}}, "received_at":1628239155216, "version":'channel', "id":'slack'}
  end

  def event_request_msteams(user:, event:, scope:)
    {"channel_message_id":'1628239154.000200', "group_id":7839866231326582371, "actor_user":{"role":1, "user_id":7839866231326643084, "profile":{"is_bot":false, "name":'gnanasuriyan.gnanaoli', "external_user_id":'U029VB1PUSF', "profile_id":7839866231326643004, "is_oauth_done":1, "profile_unique_id": user.email, "bot":false}}, "event":event || 'APP_MENTION', "channel_type":'MS_TEAMS', "client":{"name":'surya-freshmrr-service-bot-staging', "account_domain":'surya-servicebot-staging-aug-2.freshmrr.com', "account_cname":'', "channel_unique_id":'T029NCQJDAA', "owner_application_id":3, "account_id":@account.make_current.id, "channel_id":345983475, "org_id":342181577263614195, "application_id":15}, "request_id":'9cf73eec-8702-49ac-a566-fc2b5d2589e9', "metadata":{"requestTag":'9cf73eec-8702-49ac-a566-fc2b5d2589e9', "source": scope || nil}, "message":{"representative_type":'HUMAN', "values":{}, "content":{"text":'<@U02AJQXTMPA> printer issues', "type":'TEXT', "markdown_text":'VPN Issues <FC_OTHER_BOT"U3UOTHERBOT>'}}, "received_at":1628239155216, "version":'channel', "id":'msteams'}
  end

  def group_deleted_event_payload(account)
    {
      "event": 'GROUP_DELETED',
      "channel_type": 'MS_TEAMS',
      "client": {
        "account_domain": account.full_domain,
        "account_cname": '',
        "account_id": account.id
      },
      "item": {
        "id": '7839866231326675117'
      },
      "version": 'channel'
    }
  end

  def group_parent_deleted_event_payload(account)
    {
      "event": 'GROUP_PARENT_DELETED',
      "channel_type": 'MS_TEAMS',
      "client": {
        "account_domain": account.full_domain,
        "account_cname": '',
        "account_id": account.id
      },
      "item": {
        "id": '13455'
      },
      "version": 'channel'
    }
  end

  def message_delivered_event_payload(params)
    {
      "event": "MESSAGE_DELIVERED",
      "channel_type": params[:channel_type] || 'SLACK',
      "client": {
        "account_domain": "share-esmcorp.freshttl.com",
        "account_id": @account.id
      },
      "item": {
        "ext_ch_msg_id": "17107408.035229",
        "reference_id": "123abc"
      },
      "version": "channel"
    }
  end

  def add_channels_headers
    user_name = AppConfig[:freshchannel][:username]
    password = AppConfig[:freshchannel][:password]
    request.headers['Authorization'] = "Basic #{Base64.strict_encode64("#{user_name}:#{password}")}"
    request.headers['Content-Type'] = 'application/json'
  end

  def add_jwt_auth_headers
    config = Psych.load_file(Rails.root.join('config/service_configs.yml'))[Rails.env].deep_symbolize_keys!
    signature = config[:service_configs][:freshconnect]
    jwt_token = JWT.encode({"exp": 1.hour.from_now.to_i, "iss": 'freshconnect', account_id: @account.id}, signature)
    request.headers['Authorization'] = "Token #{jwt_token}"
    request.headers['Content-Type'] = 'application/json'
  end

  def add_invalid_auth_headers
    request.headers['Authorization'] = 'Invalid Test'
    request.headers['Content-Type'] = 'application/json'
  end

  def post_message(payload)
    add_channels_headers
    post :message, construct_params(payload)
  end

  # GCHAT channel payloads (service bot message controller)
  def gchat_message_received_params(account:, user:)
    {
      'metadata' => { 'source' => 'DM' },
      'app_users' => [{
        'role' => 1,
        'profile' => { 'timezone' => 'UTC', 'profile_unique_id' => user.email },
        'email' => user.email
      }],
      'message' => { 'content' => { 'text' => 'hello', 'type' => 'TEXT' } },
      'channel_message_id' => 'msg_gchat_1',
      'client' => {
        'channel_unique_id' => 'spaces/AAAAtest',
        'account_id' => account.id,
        'account_domain' => account.full_domain,
        'channel_id' => 7839866231326600794
      },
      'event' => 'MESSAGE_RECEIVED',
      'channel_type' => 'GCHAT',
      'version' => 'channel'
    }
  end

  def gchat_workspace_app_connected_params(account:, user:)
    {
      'event' => 'WORKSPACE_APP_CONNECTED',
      'channel_type' => 'GCHAT',
      'client' => {
        'account_id' => account.id,
        'channel_id' => 7839866231326600794,
        'channel_unique_id' => 'spaces/AAAAtest',
        'app_version' => '2',
        'account_domain' => account.full_domain
      },
      'app_users' => [{
        'email' => user.email,
        'profile' => { 'timezone' => 'UTC', 'profile_unique_id' => user.email }
      }],
      'version' => 'channel'
    }
  end
end
