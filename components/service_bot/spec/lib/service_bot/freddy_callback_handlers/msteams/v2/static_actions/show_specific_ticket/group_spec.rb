# frozen_string_literal: true

require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')
require_relative '../../../static_actions_intent_payload_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::ShowSpecificTicket::Group do
  include StaticActionsIntentPayloadHelper
  include TicketHelper
  include GroupHelper
  include Catalog::ItemHelper
  include ServicebotMappingsHelper

  let(:obj) { described_class }
  before { @agent.make_current }
  before_all do
    Account.current.main_portal_from_cache.make_current
    @agent.make_current
  end

  context 'when show_specific_ticket is called' do
    it 'post a ticket card to channel' do
      ticket = create_ticket
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      obj.new(params: payload(query: ticket.human_display_id, action: 'show_specific_ticket')).call
    end
  end

  context 'when ticket is associated to a group' do
    it 'adds update button in ticket template' do
      allow_any_instance_of(Catalog::Item).to receive(:icon_url).and_return("https://www.google.com")
      category = create_service_category
      service_item = create_service_item(category.id)
      ticket = create_service_request
      requested_item = create_catalog_requested_item(ticket.id, service_item.id, 1)
      group = create_group(@account, { name: 'Support' })
      ticket.group = group
      ticket.requested_catalog_items = [requested_item]
      ticket.save
      create_servicebot_mapping(@account, { group_id: ticket.group_id, external_group_id: 1, channel: 1 })
      expect(obj.new(params: payload(query: ticket.human_display_id, action: 'show_specific_ticket')).send(:buttons_list)[0][:title]).to eq('update')
      obj.new(params: payload(query: ticket.human_display_id, action: 'show_specific_ticket')).call
    end
  end

  context 'When ticket is not valid' do
    it 'Posts ticket not found message in group' do
      requester = add_new_user(@account)
      requester.make_current
      ticket = create_ticket(requester_id: requester.id)
      expect_any_instance_of(ServiceBot::Actions::PostMessage).to receive(:call).once
      obj.new(params: payload(query: "INC-#{ticket.display_id}", action: 'show_specific_ticket')).call
    end
  end

  context 'When query text is not valid' do
    it 'Posts ticket not found message in group' do
      expect(obj.new(params: payload(query: "ANC-", action: 'show_specific_ticket')).send(:ticket)).to be_nil
    end
  end
end
