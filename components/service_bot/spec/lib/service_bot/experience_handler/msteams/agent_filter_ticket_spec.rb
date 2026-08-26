# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')
require_relative './agent_filter_ticket_payload_helper.rb'
RSpec.describe ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket do
  include TicketHelper
  include AgentFilterTicketPayloadHelper
  include ServicebotMappingsHelper

  before_all do
    Account.current.main_portal_from_cache.make_current
  end

  context 'when user is not a valid agent' do
    context 'when user does not have manage ticket permission' do
      it 'returns invalid user error response' do
        @agent.make_current
        allow_any_instance_of(User).to receive(:privilege?).and_return(false)
        expect(ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload).call).to eq(invalid_user_response)
      end
    end

    context 'when user is not an agent' do
      it 'returns invalid user error response' do
        add_new_user(@account, { active: true }).make_current
        expect(ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload).call).to eq(invalid_user_response)
      end
    end
  end

  context 'when assigned tickets are not present' do
    it 'returns tickets not present error response' do
      @agent.make_current
      expect(ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload).call).to eq(tickets_not_present_response)
    end
  end

  context 'when assigned tickets are present' do
    context 'when status and priority filters are applied' do
      it 'returns ticket list response' do
        @agent.make_current
        ticket = create_ticket({ status: 2, priority: 1, responder_id: User.current.id, subject: 'sample' })
        filter_message = "You've applied the following filters:\n\n Priority: **Low** | Status: **Open**"
        expect(ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload(status: "2", priority: "1")).call).to eq(tickets_list_response(ticket, filter_message))
      end
    end

    context 'when only status filter is applied' do
      it 'returns ticket list response' do
        @agent.make_current
        ticket = create_ticket({ status: 2, responder_id: User.current.id, subject: 'sample' })
        filter_message = "You've applied the following filters:\n\n Status: **Open**"
        expect(ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload(status: "2")).call).to eq(tickets_list_response(ticket, filter_message))
      end
    end

    context 'when only priority filter is applied' do
      it 'returns ticket list response' do
        @agent.make_current
        ticket = create_ticket({ priority: 1, responder_id: User.current.id, subject: 'sample' })
        filter_message = "You've applied the following filters:\n\n Priority: **Low**"
        expect(ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload(priority: "1")).call).to eq(tickets_list_response(ticket, filter_message))
      end
    end

    context 'when no filter is applied' do
      it 'returns ticket list response' do
        @agent.make_current
        ticket = create_ticket({ responder_id: User.current.id, subject: 'sample' })
        filter_message = "No Filter Applied"
        expect(ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload).call).to eq(tickets_list_response(ticket, filter_message))
      end
    end

    context 'when assigned tickets are present in group' do
      context 'when status and priority filters are applied' do
        it 'returns ticket list response' do
          @agent.make_current
          group = create_group_with_agents(@account, agent_list: [@agent.id])
          ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2, subject: 'sample' })
          ticket.group = group
          ticket.responder_id = ticket.group.agents[0].id
          ticket.save
          create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 7839866231326711287, channel: 2 })
          filter_message = "You've applied the following filters:\n\n Priority: **Low** | Status: **Open**"
          expect(ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload(status: "2", priority: "1", group_id: 7839866231326711287)).call).to eq(tickets_list_response(ticket, filter_message, scope: 'GROUP'))
        end
      end
    end

    context 'when fs mappings are not done' do
      it 'post error on channel' do
        @agent.make_current
        group = create_group_with_agents(@account, agent_list: [@agent.id])
        ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2, subject: 'sample' })
        ticket.group = group
        ticket.responder_id = ticket.group.agents[0].id
        ticket.save
        create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 7839866231326711287, channel: 2 })
        agent_filter = ServiceBot::ExperienceHandler::Msteams::AgentFilterTicket.new(params: payload(status: "2", priority: "1", group_id: 1))
        agent_filter.call
        expect(agent_filter.send(:error_message)).to eq("This channel is not associated with any Freshservice group. Use **associate** command to map this team with Freshservice group")
      end
    end
  end
end
