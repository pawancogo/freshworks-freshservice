# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')
require_relative './ticket_assign_payload_helper.rb'
RSpec.describe ServiceBot::Msteams::Notifications::Group::TicketAssign do
  include TicketHelper
  include GroupHelper
  include Catalog::ItemHelper
  include TicketAssignPayloadHelper
  include ServicebotMappingsHelper

  before(:each) do
    @account.make_current
    @agent.make_current
  end

  context 'when ticket assigned to group' do
    it 'should send notifications to channels' do
      user = add_new_user(@account, { active: true })
      ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
      post_message_count = 0
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 1 })
      allow_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call) { post_message_count += 1 }
      group_assigned = ServiceBot::Msteams::Notifications::Group::TicketAssign.new(**payload(ticket.id, @agent.id))
      group_assigned.call
      expect(post_message_count).to eq(1)
    end
  end

  context 'when  ticket assigned to group' do
    it 'should send  template to channels' do
      user = add_new_user(@account, { active: true })
      ticket = create_ticket({ requester_id: user.id, status: 1 }, create_group(@account, { name: 'Support' }))
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 2 })
      group_assigned = ServiceBot::Msteams::Notifications::Group::TicketAssign.new(**payload(ticket.id, @agent.id))
      template = group_assigned.send(:notification_payload)
      expect(incident_template(ticket)).to eq(template.deep_symbolize_keys!)
    end
  end

  context 'when service_request ticket assigned to group' do
    it 'should send service_request template to channels' do
      allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return("https://www.google.com")
      category = create_service_category
      service_item = create_service_item(category.id)
      ticket = create_service_request
      requested_item = create_catalog_requested_item(ticket.id, service_item.id, 1)
      group = create_group(@account, { name: 'Support' })
      ticket.group = group
      ticket.requested_catalog_items = [requested_item]
      ticket.save
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 2 })
      group_assigned = ServiceBot::Msteams::Notifications::Group::TicketAssign.new(**payload(ticket.id, @agent.id))
      template = group_assigned.send(:notification_payload)
      expect(service_request_template(ticket, service_item)).to eq(template.deep_symbolize_keys!)
    end
  end

  it 'should give channels with null group_id' do
    user = add_new_user(@account, { active: true })
    ticket = create_ticket({ requester_id: user.id, status: 1 }, create_group(@account, { name: 'Support' }))
    create_servicebot_mapping(@account, { channel: 1 })
    group_assigned = ServiceBot::Msteams::Notifications::Group::TicketAssign.new(**payload(ticket.id, @agent.id))
    expect(group_assigned.send(:get_channel_id)).to eq(nil)
  end

  context 'when doer id is null' do
    it 'should give system as doer name' do
      User.reset_current
      user = add_new_user(@account, { active: true })
      ticket = create_ticket({ requester_id: user.id, status: 5 }, create_group(@account, { name: 'Support' }))
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 1 })
      group_assigned = ServiceBot::Msteams::Notifications::Group::TicketAssign.new(**payload(ticket.id, nil))
      group_assigned.call
      meta= group_assigned.send(:meta)
      expect(meta[:message]).to eq('**System** assigned ticket to this group')
    end
  end
end
