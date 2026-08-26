# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')

RSpec.describe ServiceBot::Message::Msteams::Group::AssociateHandler do
  include ServicebotMappingsHelper
  include GroupHelper

  def params(group_id:)
    {
      "metadata": {
        "request_tag": "be6c9b20-5f79-4f32-b027-440111c322e8"
      },
      "app_users": [
        {
          "role": 1,
          "user_id": 2,
          "profile": {
            "is_oauth_done": 2,
            "bot": false,
            "profile_id": 7839866231327287000,
            "name": "FNU LNU",
            "is_bot": false,
            "profile_unique_id": User.current.email,
            "external_user_id": "aae8c58c-d88d-4b77-b99e-69cbda4bd9fd"
          },
          "email": User.current.email,
          "external_user_id": "7839866231327287830"
        }
      ],
      "app_user_ids": [
        7839866231327288000
      ],
      "message": {
        "values": {},
        "content": {
          "text": "<at>ServiceBot (Freshttl)</at>associate",
          "type": "TEXT"
        }
      },
      "version": "2.0.0",
      "channel_message_id": "1691999924253",
      "ext_conversation_id": "19:2AnVEwKx51DlVJ3iBTm8DgDOVfCTPsTC_PWIdrvYxEo1@thread.tacv2",
      "channel_thread_id": "1691999924253",
      "group_parent_id": 4805,
      "group_id": group_id,
      "received_at": 1681706141939,
      "client": {
        "channel_unique_id": "abe92291-f109-4e88-9d54-2259bb87bd6c",
        "account_id": Account.current.id,
        "account_domain": "acmecorp.freshttl.com",
        "app_version": "2",
        "org_id": 460350611790661250,
        "owner_application_id": 3,
        "application_id": 3,
        "channel_id": 7839866231326607000
      },
      "event": "MESSAGE_RECEIVED",
      "region": "freshttl.com",
      "channel_type": "MS_TEAMS",
      "bundle": {
        "type": "None"
      },
      "request_id": "be6c9b20-5f79-4f32-b027-440111c322e8",
      "subdomain": "channel-us"
    }.with_indifferent_access
  end

  describe '#call' do
    context 'when user is not an admin' do
      it 'posts error message' do
        add_new_user(@account, { active: 1 }).make_current
        associate_handler = ServiceBot::Message::Msteams::Group::AssociateHandler.new(params: params(group_id: '7839834138326565143'))
        associate_handler.call
        expect(associate_handler.send(:error_payload)).to eq(response(message: I18n.t('answer_bot.do_not_have_privilege')))
      end
    end

    context 'when user is admin' do
      context 'when servicebot mapping is present' do
        it 'posts error message' do
          @agent.make_current
          create_servicebot_mapping(@account, { channel: :msteams, mappable_id: '1234', external_group_id: '7839834138326565143' })
          associate_handler = ServiceBot::Message::Msteams::Group::AssociateHandler.new(params: params(group_id: '7839834138326565143'))
          associate_handler.call
          expect(associate_handler.send(:error_payload)).to eq(response(message: I18n.t('answer_bot.templates.channel_already_associated')))
        end
      end

      context 'when all the fs groups are already assigned' do
        it 'posts error message' do
          @agent.make_current
          @account.groups.reload.destroy
          @account.groups.destroy_all
          associate_handler = ServiceBot::Message::Msteams::Group::AssociateHandler.new(params: params(group_id: '7839834138326565143'))
          associate_handler.call
          expect(associate_handler.send(:error_payload)).to eq(response(message: I18n.t('answer_bot.templates.fs_groups_already_assigned')))
        end
      end

      context 'when servicebot mappings is not present and fs group is available' do
        it 'posts success message' do
          @agent.make_current
          @account.groups.reload.destroy
          @account.groups.destroy_all
          group = create_group_with_agents(@account, { name: 'sample' })
          associate_handler = ServiceBot::Message::Msteams::Group::AssociateHandler.new(params: params(group_id: '7839834138326565143'))
          associate_handler.call
          expect(associate_handler.send(:payload)).to eq(success_response(group.id))
        end
      end
    end

    def response(message:)
      { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => message, "weight" => "Default", "wrap" => true }] }], "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.4", "msteams" => { "width" => "Full" } } } }, realm: "ms_teams", realm_thread_id: "1691999924253", group_id: "7839834138326565143", act_as: "bot" }
    end

    def success_response(group_id)
      { is_markdown: true, body: { "MS_TEAMS" => { "type" => "ADAPTIVE_CARD", "card_info" => { "type" => "AdaptiveCard", "$schema" => "http://adaptivecards.io/schemas/adaptive-card.json", "version" => "1.2", "msteams" => { "width" => "Full" }, "body" => [{ "type" => "Container", "items" => [{ "type" => "TextBlock", "text" => "Select Freshservice Group", "wrap" => true, "weight" => "Bolder", "fontType" => "Default", "size" => "Medium" }, { "type" => "Input.ChoiceSet", "id" => "group_id", "wrap" => true, "isMultiSelect" => false , "placeholder" => "Select an Option", "choices" => [{ "title" => "sample", "value" => group_id }] }] }, { "type" => "Container", "items" => [{ "type" => "ActionSet", "actions" => [{ "type" => "Action.Submit", "title" => "Submit", "data" => { "msteams" => { "type" => "messageBack", "displayText" => "associate group" }, "action_id" => "FS_SERVICE_BOT_MSTEAMS_ASSOCIATE_GROUP_CHANNEL" } }] }] }] } } }, realm: "ms_teams", realm_thread_id: "1691999924253", group_id: "7839834138326565143", act_as: "bot" }
    end
  end
end
