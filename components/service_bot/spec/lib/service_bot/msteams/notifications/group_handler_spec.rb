# frozen_string_literal: false
require 'spec_helper'
require Rails.root.join('components/service_bot/spec/helpers/servicebot_mappings_helper.rb')

RSpec.describe ServiceBot::Msteams::Notifications::GroupHandler do
  include TicketHelper
  include NoteHelper
  include Itil::ApprovalHelper
  include ServicebotMappingsHelper
  include GroupHelper

  let(:obj) { described_class }

  before_all do
    @requester = add_new_user(@account, { active: true })
    Account.current.main_portal_from_cache.make_current
  end

  context 'when group channel mapping exist' do
    context 'when ticket reply action is performed' do
      it 'calls ticket_reply handler' do
        allow_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketReply).to receive(:call).and_return('ticket_reply')
        group = create_group(@account)
        create_group_channel(group.id)
        ticket_id = create_new_ticket(group).id
        note = create_ticket_note(ticket_id)
        expect(obj.new(config_name: :ticket_reply, object_id: note.id, options: {}).call).to eq('ticket_reply')
      end
    end

    context 'when ticket property update action is performed' do
      it 'calls ticket_property_update handler' do
        allow_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketPropertyUpdate).to receive(:call).and_return('ticket_status_or_priority_changed')
        expect_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketPropertyUpdate).to receive(:call).once
        group = create_group(@account)
        additional_settings = { name: 'sample', priorities: [1, 3], channel_name: 'Sales West', external_group_parent_id: '2148' }
        create_group_channel(group.id, additional_settings)
        ticket_id = create_new_ticket(group).id
        expect(obj.new(config_name: :ticket_status_or_priority_changed, object_id: ticket_id, options: {}).call).to eq('ticket_status_or_priority_changed')
      end
    end

    context 'when servicebot mapping notification priorities is empty' do
      it 'calls ticket_property_update handler' do
        allow_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketPropertyUpdate).to receive(:call).and_return('ticket_status_or_priority_changed')
        expect_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketPropertyUpdate).to receive(:call).once
        group = create_group(@account)
        additional_settings = { name: 'sample', priorities: [], channel_name: 'Sales West', external_group_parent_id: '2148' }
        create_group_channel(group.id, additional_settings)
        ticket_id = create_new_ticket(group).id
        expect(obj.new(config_name: :ticket_status_or_priority_changed, object_id: ticket_id, options: {}).call).to eq('ticket_status_or_priority_changed')
      end
    end

    context 'when ticket group update action is performed' do
      it 'calls group_updated handler' do
        allow_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketAssign).to receive(:call).and_return('group_updated')
        expect_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketAssign).to receive(:call).once
        group = create_group(@account)
        create_group_channel(group.id)
        ticket_id = create_new_ticket(group).id
        expect(obj.new(config_name: :group_updated, object_id: ticket_id, options: { doer_id: @agent.id }).call).to eq('group_updated')
      end
    end
  end

  context 'when group channel mapping doesnt exist for group' do
    context 'when ticket reply action is performed' do
      it 'skips call to ticket_reply handler' do
        allow_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketReply).to receive(:call).and_return('ticket_reply')
        group = create_group(@account)
        ticket_id = create_new_ticket(group).id
        note = create_ticket_note(ticket_id)
        expect(obj.new(config_name: :ticket_reply, object_id: note.id, options: {}).call).to eq(nil)
      end
    end
  end

  context 'when ticket is not associated to group' do
    context 'when ticket reply action is performed' do
      it 'skips call to ticket_reply handler' do
        allow_any_instance_of(ServiceBot::Msteams::Notifications::Group::TicketReply).to receive(:call).and_return('ticket_reply')
        ticket_id = create_ticket({ requester_id: @requester.id, responder_id: @agent.id }).id
        note = create_ticket_note(ticket_id)
        expect(obj.new(config_name: :ticket_reply, object_id: note.id, options: {}).call).to eq(nil)
      end
    end
  end

  context 'when config is not valid' do
    it 'does not perform anything' do
      group = create_group(@account)
      create_group_channel(group.id)
      ticket_id = create_new_ticket(group).id
      obj.new(config_name: "", object_id: ticket_id, options: { doer_id: @requester.id }).call.should be_nil
    end
  end

  def create_ticket_note(ticket_id)
    create_note({ source: 0, ticket_id: ticket_id, user_id: @requester.id, body: 'test' })
  end

  def create_new_ticket(group)
    create_ticket({ requester_id: @requester.id, responder_id: @agent.id }, group)
  end

  def create_group_channel(group_id, additional_settings = nil)
    create_servicebot_mapping(@account, { channel: :msteams, group_id: group_id, additional_settings: additional_settings })
  end

  def group
    create_group(@account)
  end
end
