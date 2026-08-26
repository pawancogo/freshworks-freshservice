# frozen_string_literal: true
require 'spec_helper'
require 'support/helpdesk/ticket_responder_helper'
require_relative '../../helpers/ocs/incident_notification_helper'

RSpec.describe Ocs::IncidentNotificationsService, type: :serviceobject do
  include TicketHelper
  include Helpdesk::TicketResponderHelper
  include GroupHelper
  include Ocs::IncidentNotificationHelper

  let(:account) do
    @account.make_current
  end

  let(:ocs_group) do
    create_group(account, { ocs_schedule_id: 1, name: 'ocs group' })
  end

  let(:another_ocs_group) do
    create_group(account, { ocs_schedule_id: 2, name: 'Another ocs group' })
  end

  let(:non_ocs_group) do
    create_group(account, { name: 'non-ocs group' })
  end

  let(:ocs_ticket) do
    create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group)
  end

  let(:ocs_ticket_without_group) do
    create_ticket({ status: 2, subject: 'ocs ticket without group' }, nil)
  end

  let(:ocs_ticket_with_non_ocs_group) do
    create_ticket({ status: 2, subject: 'ocs ticket with non-ocs group' }, non_ocs_group)
  end

  let(:ocs_resolved_ticket) do
    create_ticket({ status: Ticket::TicketField::TicketStatus::RESOLVED, subject: 'ocs resolved ticket' }, ocs_group)
  end

  let(:ocs_group_agent) do
    agent = add_agent_to_account(account, {first_name: 'OCS', last_name: 'Agent',
                                            email: Faker::Internet.email,
                                            active: 1, role: 1
    })
    agent.save!
    ag_grp = AgentGroup.new(user_id: agent.user_id , account_id: account.id, group_id: ocs_group.id)
    ag_grp.save!
    agent
  end

  let(:non_ocs_group_agent) do
    agent = add_agent_to_account(account, {first_name: 'NonOCS', last_name: 'Agent',
                                            email: Faker::Internet.email,
                                            active: 1, role: 1
    })
    agent.save!
    ag_grp = AgentGroup.new(user_id: agent.user_id, account_id: account.id, group_id: non_ocs_group.id)
    ag_grp.save!
    agent
  end

  def ep_service_arg(ticket, transaction_type, model_changes)
    {
      incident_id: ticket.id,
      transaction_type: transaction_type,
      changes: model_changes
    }
  end

  before(:each) do
    @account.features.oncall_scheduling.create
    @agent.make_current
    Sidekiq::Testing.inline! do
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
      @account.features.major_incident.create
    end
  end

  describe 'ticket / mi update' do
    context 'responder' do
      it 'should trigger ocs if agent is removed' do
        changes = { responder_id: [ocs_group_agent.user_id, nil] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should reassign with removed group schedule when agent removed and group changes' do
        changes = { responder_id: [ocs_group_agent.user_id, nil], group_id: [ocs_group.id, another_ocs_group.id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign)
          .with(hash_including(old_schedule_id: [ocs_group.ocs_schedule_id])).and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should mark responder unassigned as eligible' do
        changes = { responder_id: [ocs_group_agent.user_id, nil] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        service = described_class.new(ep_arg)
        expect(service.send(:trigger_ep_on_responder_unassigned?)).to eq(true)
      end

      it 'should not mark responder unassigned as eligible when ticket has no group' do
        ocs_ticket_without_group.update(responder_id: ocs_group_agent.user_id)
        changes = { responder_id: [ocs_group_agent.user_id, nil] }
        ep_arg = ep_service_arg(ocs_ticket_without_group, 'update', changes)
        service = described_class.new(ep_arg)
        expect(service.send(:trigger_ep_on_responder_unassigned?)).to be_falsy
      end

      it 'should not mark responder unassigned as eligible when responder is assigned' do
        changes = { responder_id: [nil, ocs_group_agent.user_id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        service = described_class.new(ep_arg)
        expect(service.send(:trigger_ep_on_responder_unassigned?)).to eq(false)
      end

      it 'should not mark responder unassigned as eligible when ticket is inactive' do
        changes = { responder_id: [ocs_group_agent.user_id, nil] }
        ep_arg = ep_service_arg(ocs_resolved_ticket, 'update', changes)
        service = described_class.new(ep_arg)
        expect(service.send(:trigger_ep_on_responder_unassigned?)).to eq(false)
      end

      it 'should not mark responder unassigned as eligible when group is not schedule' do
        ocs_ticket_with_non_ocs_group.update(responder_id: non_ocs_group_agent.user_id)
        changes = { responder_id: [non_ocs_group_agent.user_id, nil] }
        ep_arg = ep_service_arg(ocs_ticket_with_non_ocs_group, 'update', changes)
        service = described_class.new(ep_arg)
        expect(service.send(:trigger_ep_on_responder_unassigned?)).to eq(false)
      end

      it 'should reassign when responder is unassigned' do
        changes = { responder_id: [ocs_group_agent.user_id, nil] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        service = described_class.new(ep_arg)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
        service.send(:trigger_ep_on_responder_unassigned)
      end

      it 'should call reassign with empty schedule ids when ticket has no group' do
        ocs_ticket_without_group.update(responder_id: ocs_group_agent.user_id)
        changes = { responder_id: [ocs_group_agent.user_id, nil] }
        ep_arg = ep_service_arg(ocs_ticket_without_group, 'update', changes)
        service = described_class.new(ep_arg)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign)
          .with(hash_including(old_schedule_id: [])).and_return(true)
        service.send(:trigger_ep_on_responder_unassigned)
      end
    end
  end
end
