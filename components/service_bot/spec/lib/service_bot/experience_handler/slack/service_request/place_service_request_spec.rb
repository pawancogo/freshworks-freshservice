# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceServiceRequest do
  include Catalog::ItemHelper
  before { @agent.make_current }
  before_all do
    @account = @account.make_current
    @agent.make_current
    @category = create_service_category
  end

  def slack_view_params
    @item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    value = "{\"action_id\":\"FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_GROUP\",\"display_id\":\"#{@item.display_id}\",\"parent_thread_id\":\"993223\",\"trace_id\":\"11223\"}"
    place_service_request_params(@item.display_id, 'GROUP', value)
  end

  def portal_view_params
    @item = create_bundle_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    value = "{\"action_id\":\"FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_DM\",\"display_id\":\"#{@item.display_id}\",\"trace_id\":\"11223\"}"
    place_service_request_params(@item.display_id, 'DM', value)
  end

  def item_not_found_params
    item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item.fields = [get_field({type: :custom_big_number, label: Faker::Name.first_name })]
    item.save
    display_id = item.display_id
    item.destroy!
    value = "{\"action_id\":\"FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_DM\",\"display_id\":\"#{display_id}\",\"trace_id\":\"11223\"}"
    place_service_request_params(display_id, 'DM', value)
  end

  # rubocop:disable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength
  def place_service_request_params(item_id, scope, value)
    {
    "app_users": [
      {
        "role": 2,
        "user_id": 3,
        "profile": {
          "is_oauth_done": 1,
          "bot": false,
          "profile_id": 84213,
          "name": "Sivakumar Arumugam",
          "is_bot": false,
          "profile_unique_id": "#{@agent.email}",
          "external_user_id": "U025UUP1G9J"
        }
      }
    ],
    "client": {
      "channel_unique_id": "T01E2HECPHA",
      "account_id": "#{@account.id}",
      "account_domain": "suryabot-jun-3-prestaging.freshmrr.com",
      "account_cname": "",
      "org_id": 320442483083144950,
      "name": "fs-bifrost-test",
      "owner_application_id": 3,
      "channel_id": 1569,
      "application_id": 15
    },
    "action_block": {
      "payload_type": "block_actions",
      "payload": {
        "container": {
          "ephemeral": true,
          "attachmentId": nil,
          "text": nil,
          "type": "message",
          "messageTs": "1624535120.014800",
          "app_unfurl": false,
          "channelId": "C01E91SUJ7K"
        },
        "apiAppId": "A0147QT6QJ0",
        "enterprise": nil,
        "triggerId": "2206776142115.1478592431588.068e7ebbaebc56477e93d8bb21edb5ec",
        "channel": {
          "name": "va-for-slack",
          "id": "C01E91SUJ7K"
        },
        "team": {
          "domain": "fs-bifrost-test",
          "id": "T01E2HECPHA",
          "enterpriseId": nil,
          "enterpriseName": nil
        },
        "type": "block_actions",
        "message": nil,
        "token": "dummy",
        "responseUrl": "https://hooks.slack.com/actions/T01E2HECPHA/2230263440320/x0SvuRBEr5CUcsYByJEwTPOA",
        "view": nil,
        "enterpriseInstall": false,
        "state": {
          "values": {}
        },
        "user": {
          "teamId": "T01E2HECPHA",
          "name": "sivakumar.arumugam",
          "id": "U025UUP1G9J",
          "username": "sivakumar.arumugam"
        },
        "actions": [
          {
            "initialOption": nil,
            "initialConversations": nil,
            "selectedChannel": nil,
            "type": "button",
            "selectedDate": nil,
            "selectedConversations": nil,
            "initialChannel": nil,
            "selectedConversation": nil,
            "selectedOptions": nil,
            "text": {
              "emoji": true,
              "text": ":one:",
              "type": "plain_text"
            },
            "placeholder": nil,
            "actionTs": "1624535132.115226",
            "selectedTime": nil,
            "minQueryLength": nil,
            "selectedUsers": nil,
            "initialConversation": nil,
            "selectedChannels": nil,
            "selectedUser": nil,
            "initialUser": nil,
            "selectedOption": nil,
            "url": nil,
            "initialDate": nil,
            "initialUsers": nil,
            "blockId": "/6I2f",
            "confirm": nil,
            "initialTime": nil,
            "initialChannels": nil,
            "initialOptions": nil,
            "actionId": "{\"action_id\":\"FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_#{scope}\",\"display_id\":#{item_id}}",
            "value": value
          }
        ]
      },
      "action_id": "FS_SERVICE_BOT_PLACE_SERVICE_REQUEST_IN_#{scope}",
      "scope": scope
    },
    "channel_type": "SLACK",
    "request_id": "05637629-afb1-4cf7-b08b-f7825adcdede",
    "version": "channel",
    "id": "slack"
  }.with_indifferent_access
  end
  # rubocop:enable Style/StringLiterals, Layout/SpaceAroundOperators, Metrics/MethodLength

  context 'when place service request form is raised from slack channel' do
    it 'returns continue form for service request with service description' do
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceServiceRequest.new(params: portal_view_params).call.keys).to match_array([:type, :user_id, :user_id_type, :view])
    end

    it 'returns portal page redirect form for complex SR form in slack' do
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Slack::ServiceRequest::PlaceServiceRequest.new(params: portal_view_params).call.keys).to match_array([:type, :user_id, :user_id_type, :view])
    end

    it 'returns item not found modal in slack' do
      response = ServiceBot::ExperienceHandler::Slack::ServiceRequest::RequestedItemModalSave.new(params: item_not_found_params).call
      expect(response.keys).to match_array([:type, :view])
      expect(response[:view].keys).to match_array(%w(type title close blocks))
      expect(response[:view]['title'].keys).to match_array(%w(type text emoji))
      expect(response[:view]['title']['text']).to eq('Requested Items')
      expect(response[:view]['blocks'].length).to eq(1)
      expect(response[:view]['blocks'][0].keys).to match_array(%w(type text))
      expect(response[:view]['blocks'][0]['text'].keys).to match_array(%w(type text))
      expect(response[:view]['blocks'][0]['text']['text']).to eq(I18n.t('answer_bot.templates.item_not_found'))
    end
  end
end
