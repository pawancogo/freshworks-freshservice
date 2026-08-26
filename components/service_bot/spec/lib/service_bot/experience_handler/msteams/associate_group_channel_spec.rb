# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')

RSpec.describe ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel do
  include ServicebotMappingsHelper
  include GroupHelper

  def params(group_id:, fs_group_id:)
    {
      "event": "INTERACTION",
      "app_users": [
        {
          "profile": {
            "profile_unique_id": User.current.email,
            "timezone": "Asia/Calcutta",
            "external_user_id": "d220e5d4-f0fd-4ad6-92f7-628c59b4c57d"
          },
          "user_id": "7839866231327326749"
        }
      ],
      "client": {
        "account_id": Account.current.id,
        "channel_id": "7839866231326607752",
        "organisation_id": "460350611790661229"
      },
      "channel_type": "MS_TEAMS",
      "action_block": {
        "payload_type": "submit",
        "scope": "group",
        "action_id": "message",
        "payload": {
          "type": "message",
          "timestamp": "2023-08-16T09:12:30.410Z",
          "localTimestamp": "2023-08-16T09:12:30.410Z",
          "id": "f:d1bc31dd-4f6d-eb9d-cc1c-9b303ec4f306",
          "channelId": "msteams",
          "serviceUrl": "https://smba.trafficmanager.net/amer/",
          "from": {
            "id": "29:1qpYmJ9T7Ra25B5u4ugkvcOJXleQqapWLh95911Hcll5Tm1_ZBVQeh1E8hsErU_vmIRavTITaMnfUahKfZM89Kg",
            "name": "Rehaan  Haider",
            "aadObjectId": "d220e5d4-f0fd-4ad6-92f7-628c59b4c57d"
          },
          "conversation": {
            "isGroup": true,
            "conversationType": "channel",
            "tenantId": "abe92291-f109-4e88-9d54-2259bb87bd6c",
            "id": "19:5275ad16e5054c13bed2fe59d6b30150@thread.tacv2;messageid=1692177137105",
            "name": "My testing shubham"
          },
          "recipient": {
            "id": "125",
            "name": "Freshttl Bot"
          },
          "entities": [
            {
              "locale": "en-US",
              "country": "US",
              "platform": "Mac",
              "timezone": "Asia/Calcutta",
              "type": "clientInfo"
            }
          ],
          "channelData": {
            "channel": {
              "id": "19:5275ad16e5054c13bed2fe59d6b30150@thread.tacv2"
            },
            "team": {
              "id": "19:ucGMaEgUmN-IxiYg61GrGoe0c3Zy_pkf3zg1dE0g9bY1@thread.tacv2"
            },
            "tenant": {
              "id": "abe92291-f109-4e88-9d54-2259bb87bd6c"
            },
            "source": {
              "name": "message"
            },
            "legacy": {
              "replyToId": "1:1woR5kuN9IRnVpeLVBAK-2QJbc2ZLZs-0Fgd1bBpigMc"
            }
          },
          "replyToId": "1692177139647",
          "value": {
            "action_id": "FS_SERVICE_BOT_MSTEAMS_ASSOCIATE_GROUP_CHANNEL",
            "group_id": fs_group_id
          },
          "locale": "en-US",
          "localTimezone": "Asia/Calcutta",
          "product": "FRESHSERVICE",
          "isAction": true,
          "rawTimestamp": "2023-08-16T09:12:30.41Z",
          "rawLocalTimestamp": "2023-08-16T14:42:30.41+05:30",
          "callerId": "urn:botframework:azure"
        },
        "group_id": group_id,
        "group_parent_id": 4801
      },
      "received_at": 1692177150731,
      "request_id": "07252a40-3c15-11ee-b25c-137d79d448c2",
      "version": "channel",
      "id": "msteams"
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when it is a valid request' do
      it 'posts success message' do
        @agent.make_current
        group = create_group_with_agents(@account, { name: 'sample' })
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_return(group_parents_response)
        allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_return(team_groups_response)
        associate_handler = ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel.new(params: params(group_id: '7839834138326565143', fs_group_id: group.id))
        associate_handler.call
        expect(associate_handler.send(:payload)).to eq(success_response)
      end
    end

    context 'when user is not admin' do
      it 'posts error message' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_return(group_parents_response)
        allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_return(team_groups_response)
        associate_handler = ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel.new(params: params(group_id: '7839834138326565143', fs_group_id: '1234'))
        associate_handler.call
        expect(associate_handler.send(:payload)).to eq(error_response(I18n.t('answer_bot.do_not_have_privilege')))
      end
    end

    context 'when user is admin and servicebot mapping is already present' do
      it 'posts error message' do
        @agent.make_current
        @account.groups.reload.destroy
        @account.groups.destroy_all
        group = create_group_with_agents(@account, { name: 'sample' })
        create_servicebot_mapping(@account, { channel: :msteams, mappable_id: group.id, external_group_id: '7839834138326565143' })
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_return(group_parents_response)
        allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_return(team_groups_response)
        associate_handler = ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel.new(params: params(group_id: '7839834138326565143', fs_group_id: group.id))
        associate_handler.call
        expect(associate_handler.send(:payload)).to eq(error_response(I18n.t('answer_bot.templates.channel_already_associated')))
      end
    end

    context 'when user is admin and fs group is already mapped to other servicebot mapping' do
      it 'posts error message' do
        @agent.make_current
        @account.groups.reload.destroy
        @account.groups.destroy_all
        group = create_group_with_agents(@account, { name: 'sample' })
        create_servicebot_mapping(@account, { channel: :msteams, group_id: group.id, external_group_id: '7839834138326565142' })
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_return(group_parents_response)
        allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_return(team_groups_response)
        associate_handler = ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel.new(params: params(group_id: '7839834138326565143', fs_group_id: group.id))
        associate_handler.call
        expect(associate_handler.send(:payload)).to eq(error_response(I18n.t('answer_bot.templates.group_already_associated_to_channel')))
      end
    end

    context 'when user is admin and fs group is not valid' do
      it 'posts error message' do
        @agent.make_current
        @account.groups.reload.destroy
        @account.groups.destroy_all
        allow_any_instance_of(User).to receive(:privilege?).and_return(true)
        allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_return(group_parents_response)
        allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_return(team_groups_response)
        associate_handler = ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel.new(params: params(group_id: '7839834138326565143', fs_group_id: 9999))
        associate_handler.call
        expect(associate_handler.send(:payload)).to eq(error_response(I18n.t('answer_bot.templates.invalid_group_id')))
      end
    end

    context 'when user is admin and group parent API throws error' do
      it 'posts error message' do
        begin
          @agent.make_current
          @account.groups.reload.destroy
          @account.groups.destroy_all
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_raise(StandardError)
          allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_return(team_groups_response)
          associate_handler = ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel.new(params: params(group_id: '7839834138326565143', fs_group_id: 9999))
          associate_handler.call
        rescue => e
          expect(e.message).to eq('Error :: Fetching Team data from Freshconnect services: StandardError')
        end
      end
    end

    context 'when user is admin and msteams group API throws error' do
      it 'posts error message' do
        begin
          @agent.make_current
          @account.groups.reload.destroy
          @account.groups.destroy_all
          allow_any_instance_of(User).to receive(:privilege?).and_return(true)
          allow_any_instance_of(ServiceBot::Actions::GroupParents).to receive(:call).and_return(group_parents_response)
          allow_any_instance_of(ServiceBot::Actions::MsteamsGroups).to receive(:call).and_raise(StandardError)
          associate_handler = ServiceBot::ExperienceHandler::Msteams::AssociateGroupChannel.new(params: params(group_id: '7839834138326565143', fs_group_id: 9999))
          associate_handler.call
        rescue => e
          expect(e.message).to eq('Error :: Fetching channel data from Freshconnect services: StandardError')
        end
      end
    end

    def success_response
      { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "🎊 Yay! The Freshservice group is now associated with the Microsoft teams channel", "weight" => "Default", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } } }, realm: "ms_teams", realm_thread_id: "1692177137105", group_id: "7839834138326565143", act_as: "bot" }
    end

    def error_response(message)
      { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => message, "weight" => "Default", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } } }, realm: "ms_teams", realm_thread_id: "1692177137105", group_id: "7839834138326565143", act_as: "bot" }
    end

    def team_groups_response
      Faraday::Response.new(status: 200, body: {
        "data": {
          "items":
            [
              {
                "id": "7839834138326565143",
                "realm_channel_id": "19:016fb132824343f8a6cea127de0ad803@thread.tacv2",
                "realm_channel_name": "General",
                "type": "PUBLIC"
              },
              {
                "id": "7839866231326665631",
                "realm_channel_id": "19:5d469faa68ff4d548748f1d16f43b6ad@thread.tacv2",
                "realm_channel_name": "Digital Assets Web",
                "type": "PUBLIC"
              }
            ]
        }
      }
      )
    end

    def group_parents_response
      Faraday::Response.new(status: 200, body: {
        "data": {
          "items":
            [
              {
                "group_parent_id": "4801",
                "realm_team_id": "233415f5-39c4-4360-87a6-823821cb678f",
                "realm_team_name": "Quality Assurance",
                "is_bot_present": true,
              },
              {
                "external_id": "f965522c-9023-4254-83e2-64400ead77e2",
                "name": "Sales and Marketing",
                "realm_team_id": "f965522c-9023-4254-83e2-64400ead77e2",
                "realm_team_name": "Sales and Marketing",
                "is_bot_present": false,
                "is_archived": false
              }
            ]
        }
      })
    end
  end
end
