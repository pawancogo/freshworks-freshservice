# frozen_string_literal: true
module AnswerBotHelper
  config = Psych.load_file("#{Rails.root}/config/service_configs.yml")[Rails.env].deep_symbolize_keys!
  SERVICE_CONFIGS = config[:service_configs]

  [:service_items, :solution_articles, :static_actions, :smalltalk, :unknown, :invalid_intent, :hybrid, :gibberish, :loading].each do |intent|
    define_method "#{intent}_advice_payload" do |account, portal, user_id, channel_type = :ms_teams, event = :message_received|
      freddy_advice_response_skeleton(account, portal, user_id, '', public_send("#{intent}_response"), channel_type, event)
    end
  end
  def freddy_advice_response_skeleton(account, portal, user_id, query_text, response_payload, channel_type, event)
    {
        product: 'freshservice',
        advice_callback_url: "http://#{account.full_domain}/answer_bot/freddy/intent",
        account_id: "#{account.id}",
        group_id: "#{portal&.id}",
        query_text: query_text,
        channel_context: public_send("#{channel_type}_channel_context", account, user_id, event),
         responses: [
            response_payload
        ]
    }
  end

  def ms_teams_channel_context(account, user_id, event)
    {
      user_id: user_id,
      channel_type: 'MS_TEAMS',
      user_email: @user.email,
      event_type: event,
      channel_id: '1234',
      intent_preferences: {
        solution_articles_enabled: true,
        service_items_enabled: true
      }
    }
  end

  def slack_channel_context(account, user_id, event)
    {
      channel_type: 'SLACK',
      user_email: @user.email,
      channel_id: installed_application.configs.dig('inputs', 'channel_id'),
      event_type: event,
      scope: 'DM'
    }
  end

  def service_items_response
    service_item = Catalog::Item.first
    {
        intent_type: 'service_items',
        intent_meta: {
            service_items:  [
                {
                    id_at_source: service_item.id
                }
            ]
        },
        message_text: ''
    }
  end

  def solution_articles_response
    solution_article = create_solution_article
    {
        intent_type: 'solution_articles',
        intent_meta: {
            articles: [
                {
                    id_at_source: solution_article.id
                }
            ]
        },
        message_text: ''
    }
  end

  def smalltalk_response
    {
        intent_type: 'smalltalk',
        intent_meta: {},
        message_text: 'Hi. How can I help you?'
    }
  end

  def static_actions_response
    {
        intent_type: 'static_actions',
        intent_meta: {
            action: 'show_my_tickets'
        },
        message_text:''
    }
  end

  def hybrid_response
    solution_article = create_solution_article
    service_item = Catalog::Item.first

    {
      intent_type: 'hybrid',
      nlu_intent: 'unknown',
      intent_meta: {
        hybrid: [
          {
            id_at_source: service_item.id,
            source_product: 'freshservice',
            locale: 'en',
            document_type: 'service_items'
          },
          {
            id_at_source: solution_article.id,
            source_product: 'freshservice',
            locale: 'en',
            document_type: 'solution_articles'
          }
        ]
      },
      message_text: '',
      message_html: ''
    }
  end

  def unknown_response
    {
        intent_type:  'unknown',
        intent_meta:  {},
        message_text: 'Unknown',
        nlu_intent: 'unknown'
    }
  end

  def invalid_intent_response
    {
        intent_type: 'some-invalid-intent',
        intent_meta: {},
        message_text: 'some-invalid-intent'
    }
  end

  def loading_response
    {
      intent_type:  'loading',
      intent_meta:  {},
      message_text: 'Unknown',
      nlu_intent: 'unknown'
    }
  end

  def generate_callback_jwt
    payload = {
        iss: :ml,
        exp: Time.now.to_i + 20.minutes
    }
    JWT.encode(payload, SERVICE_CONFIGS[:ml])
  end

  def freddy_intent_request(payload)
    request.headers['Authorization'] = "Bearer #{generate_callback_jwt}"
    request.headers['Content-Type'] = 'application/json'
    post :create, params: payload
  end

  def freddy_to_freshservice(payload)
    request.headers['Authorization'] = "Token #{generate_callback_jwt}"
    request.headers['Content-Type'] = 'application/json'
    post :create, params: payload, format: :json
  end

  def channels_request(account_id, user_email)
    {
        "appUser": {
            "profile": {
                "profileUniqueId": user_email
            }
        },
        "client": {
            "accountId": account_id
        },
        "channelType": 'MS_TEAMS',
        "event": 'MESSAGE_RECEIVED',
        "message": {
            "content": {
                "type": 'TEXT',
                "text": 'Hi'
            }
        },
        "version": '1.0.0'
    }
  end

  def channels_interactive_request(account_id, user_email, event: 'MESSAGE_RECEIVED')
    {
      "appUser": {
        "profile": {
          "profileUniqueId": user_email
        }
      },
      "client": {
        "accountId": account_id
      },
      "channelType": 'MS_TEAMS',
      "event": event,
      "message": {
        "content": {
          "payLoad": {
            "replyToId": '1675941202701',
            "action": 'agent_show_assigned_tickets',
            "status": 'open'
          },
          "type": 'INTERACTIVE'
        }
      },
      "version": '1.0.0'
    }
  end

  def add_channels_headers
    user_name = AppConfig[:freshchannel][:username]
    password = AppConfig[:freshchannel][:password]
    request.headers['Authorization'] = "Basic #{Base64.strict_encode64("#{user_name}:#{password}")}"
    request.headers['Content-Type'] = 'application/json'
  end

  def invalid_freddy_header
    payload = {
                iss: :freshservice,
                exp: Time.now.to_i + 20.minutes
               }
    request.headers['Authorization'] = "Bearer #{JWT.encode(payload, SERVICE_CONFIGS[:ml].reverse)}"
    request.headers['Content-Type'] = 'application/json'
  end

  def invalid_channel_headers
    user_name = AppConfig[:freshchannel][:username].reverse
    password = AppConfig[:freshchannel][:password].reverse
    request.headers['Authorization'] = "Basic #{Base64.strict_encode64("#{user_name}:#{password}")}"
    request.headers['Content-Type'] = 'application/json'
  end

  def post_message(payload)
    add_channels_headers
    post :message, params: payload
    JSON.parse(response.body)
  end
end
