# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')
RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowMyTickets::Group do
  include TicketHelper
  include GroupHelper
  include Catalog::ItemHelper
  include ServicebotMappingsHelper

  let(:obj) { described_class }
  before_all do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  context 'when group is mapped with channel' do
    it 'post tickets to channel' do
      post_message_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) {  post_message_count += 1 }
      @agent.make_current
      group = create_group_with_agents(@account, agent_list: [@agent.id])
      ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2})
      ticket.group = group
      ticket.responder_id = ticket.group.agents[0].id
      ticket.save
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 2 })
      allow_any_instance_of(ServicebotMappings).to receive(:mappble_id).and_return(ticket.group_id)
      obj.new(params: { channel_context: { channel_type: 'ms_teams' , group_id: 1} }).call
      expect(post_message_count).to eq(1)
    end
  end
  context 'when user dont have access' do
    it 'post error to channel' do
      post_message_count = 0
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) {  post_message_count += 1 }
      req = add_new_user(@account).make_current
      group = create_group_with_agents(@account, agent_list: [req.id])
      ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2})
      ticket.group = group
      ticket.responder_id = ticket.group.agents[0].id
      ticket.save
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 2 })
      allow_any_instance_of(ServicebotMappings).to receive(:mappble_id).and_return(ticket.group_id)
      my_tickets_obj = obj.new(params: { channel_context: { channel_type: 'ms_teams' , group_id: 1} })
      my_tickets_obj.call
      error_message = my_tickets_obj.send(:error_message)
      expect(error_message).to eq(I18n.t('answer_bot.do_not_have_privilege'))
      expect(post_message_count).to eq(1)
    end
  end

  context 'when user dont have mappings' do
    it 'post error to channel' do
      @agent.make_current
      group = create_group_with_agents(@account, agent_list: [@agent.id])
      ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2})
      ticket.group = group
      ticket.responder_id = ticket.group.agents[0].id
      ticket.save
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 2 })
      allow_any_instance_of(ServicebotMappings).to receive(:mappble_id).and_return(ticket.group_id)
      my_tickets_obj = obj.new(params: { channel_context: { channel_type: 'ms_teams' , group_id: 2} })
      my_tickets_obj.call
      error_message = my_tickets_obj.send(:error_message)
      expect(error_message).to eq(I18n.t('answer_bot.no_channel_associated'))
    end
  end

  context 'when user dont have tickets' do
    it 'post error to channel' do
      @agent.make_current
      group = create_group_with_agents(@account, agent_list: [@agent.id])
      ticket = create_ticket({ requester_id: add_new_user(@account).id, status: 2})
      ticket.group = group
      ticket.save
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 2 })
      allow_any_instance_of(ServicebotMappings).to receive(:mappble_id).and_return(ticket.group_id)
      my_tickets_obj = obj.new(params: { channel_context: { channel_type: 'ms_teams' , group_id: 1} })
      my_tickets_obj.call
      error_message = my_tickets_obj.send(:error_message)
      expect(error_message).to eq(I18n.t('answer_bot.no_tickets_assigned_to_group'))
    end
  end
end
