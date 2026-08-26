# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')

RSpec.describe ServiceBot::ExperienceHandler::Msteams::FetchGroupTickets do
  include ServicebotMappingsHelper

  def params(group_id:)
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": "sample@5rtlmc.onmicrosoft.com",
            "timezone": "Asia/Calcutta",
            "external_user_id": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "user_id": "7839866231327326745"
        }
      ],
      "client": {
        "account_id": 1,
        "channel_id": "7839866231326607752",
        "organisation_id": "460350611790661229"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        group_id: group_id,
        "payload_type": "submit",
        "scope": "personal",
        "action_id": "message",
        "payload": {
          "type": "message",
          "timestamp": "2023-08-14T10:08:13.592Z",
          "localTimestamp": "2023-08-14T10:08:13.592Z",
          "id": "f:828bdf63-20ea-4e80-4efa-b2939ac7cda7",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1fBMtfded1BEQOhPid_Il7qS-qWC4boSzdDWJwn7ABzdWfx1ekZVoMGzjbk9l3twYfy7gUoV88lM-wGsFM_DOFA",
            "name": "sample",
            "aadObjectId": "ac589211-71be-4633-b5b8-f9cdd938d057"
          },
          "conversation": {
            "conversationType": "personal",
            "tenantId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
            "id": "a:194jf_8YMoySUrGYQ5vRjuQ4JnNzjaww5bmfzr55v2aSIITcqVcacYw2xnTm5MCCOxPyIjvlsZjhpieQkiWPXnsI-kPPI4PbchtyJFXQ8okorOpGLwQ2ddmG-FbgxEteQ"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-AU",
              "country": "AU",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "tenant": {
              "id": "abe92291-f109-4e88-9d54-2259bb87bd6c"
            },
            "source": {
              "name": "message"
            },
            "legacy": {
              "replyToId": "1:1wW7XGIujK_ZPpX7gYNCrJ1ONOk8A1rJOHUExUQuBsBU"
            }
          },
          "replyToId": "1692007643613",
          "value": {
            "event_type": "message_received",
            "action_id": "FS_SERVICE_BOT_MSTEAMS_FETCH_GROUP_TICKETS",
            "priority": "1,3,4",
            "status": "4,2,5"
          },
          "locale": "en-AU",
          "localTimezone": "Asia/Calcutta",
          "product": "FRESHSERVICE",
          "isAction": true,
          "rawTimestamp": "2023-08-14T10:08:13.592Z",
          "rawLocalTimestamp": "2023-08-14T15:38:13.592+05:30",
          "callerId": "urn:botframework:azure"
        }
      },
      "received_at": 1692007693879,
      "request_id": "7b0188a0-3a8a-11ee-8007-832b67f64713",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when user request fetch group tickets' do
      it 'calls group scope' do
        add_new_user(@account, { active: 1 }).make_current
        expect_any_instance_of(ServiceBot::Msteams::FetchGroupTickets).to receive(:call).once
        dissociate_handler = ServiceBot::ExperienceHandler::Msteams::FetchGroupTickets.new(params: params(group_id: '7839834138326565123'))
        dissociate_handler.call
      end

      it 'calls dm scope' do
        add_new_user(@account, { active: 1 }).make_current
        expect_any_instance_of(ServiceBot::Msteams::FetchGroupTickets).to receive(:call).once
        dissociate_handler = ServiceBot::ExperienceHandler::Msteams::FetchGroupTickets.new(params: params(group_id: nil))
        dissociate_handler.call
      end
    end
  end
end
