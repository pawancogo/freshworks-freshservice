# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')

RSpec.describe ServiceBot::Message::Msteams::Group::FetchTickets do
  include TicketHelper
  include GroupHelper
  include ServicebotMappingsHelper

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
          "text": "<at>ServiceBot (Freshttl)</at>fetch group tickets",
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
    context 'when user request fetch tickets' do
      it 'it post buttons in group scope' do
        post_message_count = 0
        allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) { post_message_count += 1 }
        @agent.make_current
        group = create_group_with_agents(@account, agent_list: [@agent.id])
        ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2 })
        ticket.group = group
        ticket.responder_id = ticket.group.agents[0].id
        ticket.save
        create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 7839866231326711287, channel: 2 })
        fetch_ticket = ServiceBot::Message::Msteams::Group::FetchTickets.new(params: params(group_id: '7839866231326711287'))
        fetch_ticket.call
        expect(post_message_count).to eq(1)
      end

      it 'calls dm scope' do
        add_new_user(@account, { active: 1 }).make_current
        fetch_ticket = ServiceBot::Message::Msteams::Group::FetchTickets.new(params: params(group_id: nil))
        fetch_ticket.call
      end
    end

    context 'when user does not have access' do
      it 'it post error in group scope' do
        add_new_user(@account).make_current
        group = create_group_with_agents(@account, agent_list: [@agent.id])
        ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2 })
        ticket.group = group
        ticket.responder_id = ticket.group.agents[0].id
        ticket.save
        create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 7839866231326711287, channel: 2 })
        fetch_ticket = ServiceBot::Message::Msteams::Group::FetchTickets.new(params: params(group_id: '7839866231326711287'))
        fetch_ticket.call
        expect(fetch_ticket.send(:message)).to eq(I18n.t('answer_bot.do_not_have_privilege'))
      end
    end

    context 'when fs group is not mapped' do
      it 'it post error in group scope' do
        @agent.make_current
        group = create_group_with_agents(@account, agent_list: [@agent.id])
        ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2 })
        ticket.group = group
        ticket.responder_id = ticket.group.agents[0].id
        ticket.save
        create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 7839866231326711287, channel: 2 })
        fetch_ticket = ServiceBot::Message::Msteams::Group::FetchTickets.new(params: params(group_id: 1))
        fetch_ticket.call
        expect(fetch_ticket.send(:message)).to eq(I18n.t('answer_bot.no_channel_associated'))
      end
    end
  end
end
