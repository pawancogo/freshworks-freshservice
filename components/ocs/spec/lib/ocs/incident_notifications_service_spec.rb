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

  let(:non_ocs_group) do
    create_group(account, { name: 'non-ocs group' })
  end

  let(:ocs_group) do
    create_group(account, { ocs_schedule_id: 1, name: 'ocs group' })
  end

  let(:another_ocs_group) do
    create_group(account, { ocs_schedule_id: 2, name: 'Another ocs group' })
  end

  let(:ticket_with_no_group) do
    create_ticket({ status: 2, subject: 'non-ocs ticket' }, nil)
  end

  let(:non_ocs_ticket) do
    create_ticket({ status: 2, subject: 'non-ocs ticket' }, non_ocs_group)
  end

  let(:non_ocs_resolved_ticket) do
    create_ticket({ status: Ticket::TicketField::TicketStatus::RESOLVED, subject: 'non-ocs resolved ticket' }, non_ocs_group)
  end

  let(:ocs_ticket) do
    create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group)
  end

  let(:ticket_with_assignee_without_group) do
    create_ticket({ status: 2, subject: 'ticket with group but with assignee', responsder_id: ocs_group_agent.id}, nil)
  end

  let(:ocs_mi) do
    Current::MajorIncident.mim_event!
    create_ticket({ status: 2, subject: 'ocs ticket', ticket_type: TicketConstants::MAJOR_INCIDENT }, ocs_group)
  end

  let(:non_ocs_mi) do
    Current::MajorIncident.mim_event!
    create_ticket({ status: 2, subject: 'non-ocs ticket', ticket_type: TicketConstants::MAJOR_INCIDENT }, non_ocs_group)
  end

  let(:ocs_resolved_ticket) do
    create_ticket({ status: Ticket::TicketField::TicketStatus::RESOLVED, subject: 'ocs ticket' }, ocs_group)
  end

  let(:ocs_closed_ticket) do
    create_ticket({ status: Ticket::TicketField::TicketStatus::CLOSED, subject: 'ocs ticket' }, ocs_group)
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
    agent = add_agent_to_account(account, {first_name: "testing2", last_name: "lname",
                                           email: Faker::Internet.email,
                                           active: 1, role: 1
    })
    agent.save!
    ag_grp = AgentGroup.new(user_id: agent.user_id, account_id:  account.id, group_id: non_ocs_group.id)
    ag_grp.save!
    agent
  end

  let(:subject_changes) do
    {
      subject: ['Old subject', 'New Subject']
    }
  end

  let(:ticket_deleted) do
    {
      deleted: [false, true]
    }
  end

  let(:ticket_spam) do
    {
      spam: [false, true]
    }
  end

  let(:incident_to_service_request) do
    {
      ticket_type: ["Incident", "Service Request"], group_id: [nil, 3]
    }
  end

  let(:incident_to_mi) do
    {
      ticket_type: ["Incident", "Major Incident"]
    }
  end

  let(:mi_to_incident) do
    {
      ticket_type: ["Major Incident", "Incident"]
    }
  end

  let(:create_args) do
    {
      incident_id: ocs_ticket.id,
      transaction_type: :create,
      changes: { status: [0, 2] }
    }
  end

  let(:oncall_client_arg) do
    {
      schedule_id: ocs_ticket.group.ocs_schedule_id,
      incident: {
        id: ocs_ticket.id,
        subject: ocs_ticket.subject,
        priority: ocs_ticket.priority,
        human_display_id: ocs_ticket.human_display_id,
        display_id: ocs_ticket.display_id
      }
    }
  end

  let(:non_ocs_ticket_with_responder_groups) do
    create_responder_groups(non_ocs_ticket, another_ocs_group, account)
  end

  let(:non_ocs_mi_with_responder_groups) do
    create_responder_groups(non_ocs_mi, another_ocs_group, account)
  end

  let(:ocs_ticket_with_responder_groups) do
    create_responder_groups(ocs_ticket, another_ocs_group, account)
  end

  let(:ticket_with_no_group_with_responder_groups) do
    create_responder_groups(ticket_with_no_group, another_ocs_group, account)
  end

  let(:epoch_time) { Time.now.to_i * 1000 }

  def ep_service_arg(ticket, transaction_type, model_changes)
    {
      incident_id: ticket.id,
      transaction_type: transaction_type,
      changes: model_changes # @model_changes.slice(:status, :responder_id, :group_id, :deleted)
    }
  end

  def start_args(ticket, new_schedule_id)
    {
      account_id: account.id,
      incident_id: ticket.id,
      incident:
      { subject: ticket.subject,
        priority: ticket.priority,
        human_display_id: ticket.human_display_id,
        display_id: ticket.display_id,
        notification_group: [
          {
            schedule_id: new_schedule_id,
            responder_group: false
          }
        ],
        individual_responders:[],
        urgency: ticket.urgency,
        impact: ticket.impact,
        tags: ticket.tags.map { |tag| tag.name },
        type: ticket.ticket_type,
        source: ticket.source,
        status: ticket.status,
        category: ticket.category,
        sub_category: ticket.sub_category,
        item_category: ticket.item_category,
        custom_field: ticket.custom_field,
        workspace_id: ticket.workspace_id
      }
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

  describe 'ticket / mi create' do
    it 'should not trigger ocs if group is nil' do
      ep_arg = ep_service_arg(ticket_with_no_group, 'create', subject_changes)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(nil)
    end

    it 'should not trigger ocs if ticket has non-ocs group' do
      ep_arg = ep_service_arg(non_ocs_ticket, 'create', { status: [nil, Ticket::TicketField::TicketStatus::OPEN] })
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(nil)
    end

    it 'should not trigger ocs if MI has non-ocs group', ocs: true do
      ep_arg = ep_service_arg(non_ocs_mi, 'create', { status: [nil, Ticket::TicketField::TicketStatus::OPEN] })
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(nil)
    end

    it 'should not trigger ocs if responder is assigned' do
      ocs_ticket.update_ticket_attributes({ responder_id: ocs_group_agent.user_id})
      ep_arg = ep_service_arg(ocs_ticket, 'create', { status: [nil, Ticket::TicketField::TicketStatus::OPEN], responder_id: [nil, ocs_group_agent.id] })
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(nil)
    end

    it 'should not trigger ocs if ticket is not active' do
      ocs_ticket.update_ticket_attributes({ status: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample})
      ep_arg = ep_service_arg(ocs_ticket, 'create', { status: [nil, ocs_ticket.status], responder_id: [nil, ocs_group_agent.id] })
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(nil)
    end

    it 'should trigger ocs if oncall ticket is created' do
      ep_arg = ep_service_arg(ocs_ticket, 'create', { status: [nil, Ticket::TicketField::TicketStatus::OPEN] })
      expect(Oncall::Api::IncidentNotification).to receive(:start).once.and_return(true)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end

    it 'should trigger ocs if oncall MI is created', ocs: true do
      ep_arg = ep_service_arg(ocs_mi, 'create', { status: [nil, Ticket::TicketField::TicketStatus::OPEN] })
      expect(Oncall::Api::IncidentNotification).to receive(:start).once.and_return(true)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end
  end

  describe 'ticket / mi update' do
    context 'group scenarios' do
      it 'should not trigger ocs if previous group is nil and current group is nil' do
        ep_arg = ep_service_arg(ticket_with_no_group, 'update', subject_changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should not trigger ocs if previous group is nil and current group is not ocs' do
        changes = { group_id: [nil, non_ocs_group.id] }
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should trigger ocs if previous group is nil and current group is ocs' do
        changes = { group_id: [nil, ocs_group.id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        headers = {}.tap do |hsh|
          hsh['account-domain'] = account.full_domain
        end
        expect(Oncall::Api::IncidentNotification).to receive(:start).with(hash_including(timestamp: ep_arg[:timestamp]), hash_including(headers: headers)).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs for MI if previous group is nil and current group is ocs', ocs: true do
        changes = { group_id: [nil, ocs_group.id] }
        ep_arg = ep_service_arg(ocs_mi, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:start).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs if previous group is not ocs and current group is nil' do
        changes = { group_id: [non_ocs_group.id, nil] }
        ep_arg = ep_service_arg(ticket_with_no_group, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should not trigger ocs if previous group is not ocs and current group is not ocs' do
        changes = { group_id: [non_ocs_group.id, non_ocs_group.id] }
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should trigger ocs if previous group is not ocs and current group is ocs' do
        changes = { group_id: [non_ocs_group.id, ocs_group.id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:start).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs for MI if previous group is not ocs and current group is ocs', ocs: true do
        changes = { group_id: [non_ocs_group.id, ocs_group.id] }
        ep_arg = ep_service_arg(ocs_mi, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:start).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if previous group is ocs and current group is nil' do
        changes = { group_id: [ocs_group.id, nil] }
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs for MI if previous group is ocs and current group is nil', ocs: true do
        changes = { group_id: [ocs_group.id, nil] }
        ep_arg = ep_service_arg(non_ocs_mi, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:destroy).with(hash_including(timestamp: ep_arg[:timestamp])).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if previous group is ocs and current group is non-ocs' do
        changes = { group_id: [ocs_group.id, non_ocs_group.id] }
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs for MI if previous group is ocs and current group is non-ocs', ocs: true do
        changes = { group_id: [ocs_group.id, non_ocs_group.id] }
        ep_arg = ep_service_arg(non_ocs_mi, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if previous group is ocs and current group is ocs' do
        changes = { group_id: [ocs_group.id, another_ocs_group.id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if OCS group is detached from the ticket along with change in status' do
        changes = { group_id: [ocs_group.id, non_ocs_group.id],
                    status: [Ticket::TicketField::TicketStatus::OPEN, Ticket::TicketField::TicketStatus::RESOLVED] }
        ep_arg = ep_service_arg(non_ocs_resolved_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if OCS group is reattached from the ticket along with change in status' do
        changes = { group_id: [another_ocs_group.id, ocs_group.id],
                    status: [Ticket::TicketField::TicketStatus::OPEN, Ticket::TicketField::TicketStatus::RESOLVED] }
        ep_arg = ep_service_arg(ocs_resolved_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs for MI if previous group is ocs and current group is ocs', ocs: true do
        changes = { group_id: [ocs_group.id, another_ocs_group.id] }
        ep_arg = ep_service_arg(ocs_mi, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).with(hash_including(timestamp: ep_arg[:timestamp])).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs on group addition if agent is already assigned' do
        changes = { group_id: [nil, ocs_group.id] }
        ep_arg = ep_service_arg(ticket_with_assignee_without_group, 'update', changes)
        expect(Oncall::Api::IncidentNotification).not_to receive(:start)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end
    end

    context 'status' do
      it 'should trigger ocs when ticket status is still active from pending state' do
        changes = { status: [Ticket::TicketField::TicketStatus::PENDING, Ticket::TicketField::TicketStatus::OPEN] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).with(hash_including(timestamp: ep_arg[:timestamp])).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs when ticket status is still resolved' do
        allow_any_instance_of(described_class).to receive(:resolved_now?).and_return(false)
        ocs_ticket.update!(status: Ticket::TicketField::TicketStatus::RESOLVED)
        changes = { status: [Ticket::TicketField::TicketStatus::PENDING, Ticket::TicketField::TicketStatus::RESOLVED] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should trigger clear for ticket with responders but no group assigned when the status is set to resolve' do
        changes = { status: [Ticket::TicketField::TicketStatus::PENDING, Ticket::TicketField::TicketStatus::RESOLVED] }
        ticket = ticket_with_no_group_with_responder_groups.ticket
        ticket.update!(ticket_type: TicketConstants::INCIDENT, status: Ticket::TicketField::TicketStatus::RESOLVED)
        ep_arg = ep_service_arg(ticket_with_no_group_with_responder_groups.ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        expect(Oncall::Api::IncidentNotification).to receive(:clear).and_return(accepted_response)
        described_class.new(ep_arg).trigger_ep
      end

      it 'should trigger ocs if ticket is resolved with responder_groups' do
        changes = { status: [Ticket::TicketField::TicketStatus::OPEN, Ticket::TicketField::TicketStatus::CLOSED] }
        ticket = non_ocs_ticket_with_responder_groups.ticket
        ep_arg = ep_service_arg(ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        expect(Oncall::Api::IncidentNotification).to receive(:clear).with(hash_including(timestamp: ep_arg[:timestamp])).once.and_return(true)
        ticket.update_ticket_attributes({ status: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample})
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs and clear if ticket is resolved' do
        changes = { status: [Ticket::TicketField::TicketStatus::OPEN, Ticket::TicketField::TicketStatus::CLOSED] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        expect(Oncall::Api::IncidentNotification).to receive(:resolve).with(hash_including(timestamp: ep_arg[:timestamp])).once.and_return(true)
        ocs_ticket.update_ticket_attributes({ status: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample})
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs if ticket is moved from resolved to closed' do
        changes = { status: [Ticket::TicketField::TicketStatus::RESOLVED, Ticket::TicketField::TicketStatus::CLOSED] }
        ep_arg = ep_service_arg(ocs_closed_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end
    end

    context 'responder' do

      it 'should not trigger ocs if agent assigned for non ocs ticket' do
        changes = { responder_id: [nil, non_ocs_group_agent.user_id] }
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should not trigger ocs if ocs agent assigned is for non ocs ticket' do
        changes = { responder_id: [nil, ocs_group_agent.user_id] }
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should trigger ocs if agent assigned' do
        changes = { responder_id: [nil, ocs_group_agent.user_id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        expect(Oncall::Api::IncidentNotification).to receive(:stop).with(hash_including(timestamp: ep_arg[:timestamp])).and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs if agent is assigned for non_ocs ticket' do
        changes = { responder_id: [nil, non_ocs_group_agent.user_id] }
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should not trigger ocs if agent is assigned with ticket responders ' do
        changes = { responder_id: [nil, non_ocs_group_agent.user_id]}
        ep_arg = ep_service_arg(non_ocs_ticket_with_responder_groups.ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should not trigger ocs if agent is reassigned with ticket responders ' do
        changes = { responder_id: [ocs_group_agent.user_id, non_ocs_group_agent.user_id]}
        ep_arg = ep_service_arg(non_ocs_ticket_with_responder_groups.ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should not trigger ocs if agent is reassigned with ticket responders ' do
        changes = { responder_id: [ocs_group_agent.user_id, non_ocs_group_agent.user_id]}
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should trigger ocs if agent assigned along with change in ocs_group' do
        changes = { responder_id: [nil, ocs_group_agent.user_id], group_id: [ another_ocs_group.id, ocs_group.id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        args = start_args(ocs_ticket, ocs_group.ocs_schedule_id)
        args[:old_schedule_id] = [another_ocs_group.ocs_schedule_id]
        args[:old_user_id] = []
        args[:query_params] = {trigger_notification: false}
        args[:timestamp] = ep_arg[:timestamp]
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).with(args).once
        described_class.new(ep_arg).trigger_ep
      end

      it 'should trigger ocs if agent reassigned and along with reassign new ocs_group' do
        changes = { responder_id: [nil, ocs_group_agent.user_id], group_id: [ another_ocs_group.id, ocs_group.id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        args = start_args(ocs_ticket, ocs_group.ocs_schedule_id)
        args[:query_params] = {trigger_notification: false}
        args[:old_schedule_id] = [another_ocs_group.ocs_schedule_id]
        args[:old_user_id] = []
        args[:timestamp] = ep_arg[:timestamp]
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).with(args).once
        described_class.new(ep_arg).trigger_ep
      end

      it 'should trigger ocs if agent assigned and along with assigning new ocs_group' do
        timestamp = epoch_time
        changes = { responder_id: [nil, ocs_group_agent.user_id], group_id: [nil, ocs_group.id] }
        args = start_args(ocs_ticket, ocs_group.ocs_schedule_id)
        args[:query_params] = {trigger_notification: false}
        args[:timestamp] = timestamp
        headers = {}.tap do |hsh|
          hsh['account-domain'] = account.full_domain
        end
        expect(Oncall::Api::IncidentNotification).to receive(:start).with(args, headers: headers).once
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = timestamp
        described_class.new(ep_arg).trigger_ep
      end

      it 'should trigger ocs if agent reassigned and along with assigning new ocs_group' do
        timestamp = epoch_time
        changes = { responder_id: [1, ocs_group_agent.user_id], group_id: [nil, ocs_group.id] }
        args = start_args(ocs_ticket, ocs_group.ocs_schedule_id)
        args[:timestamp] = timestamp
        args[:query_params] = {trigger_notification: false}
        headers = {}.tap do |hsh|
          hsh['account-domain'] = account.full_domain
        end
        expect(Oncall::Api::IncidentNotification).to receive(:start).with(args, headers: headers).once
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = timestamp
        described_class.new(ep_arg).trigger_ep
      end

      it 'should trigger ocs if agent is removed' do
        changes = { responder_id: [ocs_group_agent.user_id, nil] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs if agent is changed' do
        changes = { responder_id: [5, ocs_group_agent.user_id] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end
    end

    context 'priority change' do
      it 'should not trigger ocs if priority changed for non ocs ticket' do
        changes = {
          priority: [
            TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
            TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          ]
        }
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should trigger ocs if priority changed for ocs ticket' do
        changes = {
          priority: [
            TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
            TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          ]
        }
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs if priority changed for inactive ocs ticket' do
        changes = {
          priority: [
            TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
            TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          ]
        }
        # expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
        ep_arg = ep_service_arg(ocs_resolved_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      context 'with ocs ticket' do
        context 'with responder groups assigned' do
          context 'with an existing assignee' do
            it 'should not trigger ocs with reassign if priority is changed' do
              ticket = ocs_ticket_with_responder_groups.ticket
              ticket.update(responder_id: ocs_group_agent.user_id)
              changes = {
                priority: [
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
                ]
              }
              ep_arg = ep_service_arg(ticket, 'update', changes)
              expect(Oncall::Api::IncidentNotification).not_to receive(:reassign)
              result = described_class.new(ep_arg).trigger_ep
              expect(result).to eq(nil)
            end
          end

          context 'without an existing assignee' do
            it 'should trigger ocs if priority is changed' do
              ticket = ocs_ticket_with_responder_groups.ticket
              ticket.update(responder_id: nil)
              changes = {
                priority: [
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
                ]
              }
              ep_arg = ep_service_arg(ticket, 'update', changes)
              allow(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
              expect(Oncall::Api::IncidentNotification).to receive(:reassign)
              result = described_class.new(ep_arg).trigger_ep
              expect(result).to eq(true)
            end
          end
        end

        context 'with responder groups not assigned' do
          context 'with an existing assignee' do
            it 'should not trigger ocs if priority is changed' do
              resp_ticket = create_ticket(
                {
                  status: Ticket::TicketField::TicketStatus::OPEN,
                  subject: 'ocs ticket',
                  responder_id: ocs_group_agent.user_id
                },
                ocs_group
              )
              changes = {
                priority: [
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
                ]
              }
              ep_arg = ep_service_arg(resp_ticket, 'update', changes)
              result = described_class.new(ep_arg).trigger_ep
              expect(result).to eq(nil)
            end
          end

          context 'without an existing assignee' do
            it 'should trigger ocs if priority is changed for ocs ticket' do
              resp_ticket = create_ticket(
                {
                  status: Ticket::TicketField::TicketStatus::OPEN,
                  subject: 'ocs ticket',
                  responder_id: nil
                },
                ocs_group
              )
              changes = {
                priority: [
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
                ]
              }
              ep_arg = ep_service_arg(resp_ticket, 'update', changes)
              allow(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
              expect(Oncall::Api::IncidentNotification).to receive(:reassign)
              result = described_class.new(ep_arg).trigger_ep
              expect(result).to eq(true)
            end
          end
        end
      end

      context 'with non-ocs ticket' do
        context 'with responder groups assigned' do
          context 'with an existing assignee' do
            it 'should not trigger ocs if priority is changed' do
              ticket = ocs_ticket_with_responder_groups.ticket
              # creating an agent withing the same group that of the ticket
              AgentGroup.create!(user_id: @agent.id , account_id: account.id, group_id: ticket.group.id)
              ticket.update(responder_id: @agent.id)
              changes = {
                priority: [
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
                ]
              }
              ep_arg = ep_service_arg(ticket, 'update', changes)
              expect(Oncall::Api::IncidentNotification).not_to receive(:reassign)
              result = described_class.new(ep_arg).trigger_ep
              expect(result).to eq(nil)
            end
          end

          context 'without an existing assignee' do
            it 'should not trigger ocs if priority is changed' do
              ticket = non_ocs_ticket_with_responder_groups.ticket
              ticket.update(responder_id: nil)
              changes = {
                priority: [
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
                ]
              }
              ep_arg = ep_service_arg(ticket, 'update', changes)
              expect(Oncall::Api::IncidentNotification).not_to receive(:reassign)
              result = described_class.new(ep_arg).trigger_ep
              expect(result).to eq(nil)
            end
          end
        end

        context 'with responder groups not assigned' do
          context 'with an existing assignee' do
            it 'should not trigger ocs if priority is changed for ocs ticket' do
              resp_ticket = create_ticket(
                {
                  status: Ticket::TicketField::TicketStatus::OPEN,
                  subject: 'ocs ticket',
                  responder_id: non_ocs_group_agent.user_id
                },
                non_ocs_group
              )
              changes = {
                priority: [
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
                ]
              }
              ep_arg = ep_service_arg(resp_ticket, 'update', changes)
              expect(Oncall::Api::IncidentNotification).not_to receive(:reassign)
              result = described_class.new(ep_arg).trigger_ep
              expect(result).to eq(nil)
            end
          end

          context 'without an existing assignee' do
            it 'should not trigger ocs if priority is changed for ocs ticket' do
              resp_ticket = create_ticket(
                {
                  status: Ticket::TicketField::TicketStatus::OPEN,
                  subject: 'ocs ticket',
                  responder_id: non_ocs_group_agent.user_id
                },
                non_ocs_group
              )
              changes = {
                priority: [
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium],
                  TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
                ]
              }
              ep_arg = ep_service_arg(resp_ticket, 'update', changes)
              expect(Oncall::Api::IncidentNotification).not_to receive(:reassign)
              result = described_class.new(ep_arg).trigger_ep
              expect(result).to eq(nil)
            end
          end
        end
      end
    end

    context 'reopen' do
      let(:changes) do
        {
          status: [
            Ticket::TicketField::TicketStatus::RESOLVED,
            Ticket::TicketField::TicketStatus::OPEN
          ]
        }
      end

      context 'when ocs ticket is repoened from resolved state' do
        it 'should trigger ocs' do
          expect(Oncall::Api::IncidentNotification).to receive(:reassign).once.and_return(true)
          ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
          result = described_class.new(ep_arg).trigger_ep
          expect(result).to eq(true)
        end
      end

      context 'for non ocs ticket' do
        it 'should not trigger ocs for non ocs ticket' do
          expect(Oncall::Api::IncidentNotification).to receive(:reassign).never
          ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
          result = described_class.new(ep_arg).trigger_ep
          expect(result).to eq(nil)
        end
      end

      context 'for ocs ticket' do
        context 'with responder group' do
          it 'should not trigger ocs if ticket has no group' do
            ticket = ticket_with_no_group_with_responder_groups.ticket
            expect(Oncall::Api::IncidentNotification).to receive(:reassign).never
            ep_arg = ep_service_arg(ticket, 'update', changes)
            result = described_class.new(ep_arg).trigger_ep
            expect(result).to eq(nil)
          end

          it 'should not trigger ocs if ticket has non ocs group' do
            ticket = non_ocs_ticket_with_responder_groups.ticket
            expect(Oncall::Api::IncidentNotification).to receive(:reassign).never
            ep_arg = ep_service_arg(ticket, 'update', changes)
            result = described_class.new(ep_arg).trigger_ep
            expect(result).to eq(nil)
          end
        end

        it 'should not trigger ocs if ticket has an assignee' do
          ocs_ticket.update_ticket_attributes({ responder_id: ocs_group_agent.user_id})
          expect(Oncall::Api::IncidentNotification).to receive(:reassign).never
          ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
          result = described_class.new(ep_arg).trigger_ep
          expect(result).to eq(nil)
        end

        it 'should trigger ocs for unassigned and unacknowledged ticket' do
          expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
          ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
          result = described_class.new(ep_arg).trigger_ep
          expect(result).to eq(true)
        end

        it 'should trigger ocs for unassigned and acknowledged ticket' do
          ocs_ticket.update_ticket_attributes({ acknowledged_by_id: non_ocs_group_agent.user_id})
          expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
          ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
          result = described_class.new(ep_arg).trigger_ep
          ocs_ticket.reload
          expect(ocs_ticket.acknowledged_by_id). to eq(nil)
          expect(ocs_ticket.acknowledged_at). to eq(nil)
          expect(result).to eq(true)
        end
      end
    end

    context 'acknowledge' do
      it 'should not trigger ocs if unacknowledged' do
        changes = {}
        changes[:acknowledged_by_id] = [ocs_group_agent.user_id, nil]
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should not set ocs_in_sync when acknowledge fails' do
        expect(Oncall::Api::IncidentNotification).to receive(:acknowledge).and_return(unaccepted_response)
        ocs_ticket.acknowledged_by_id = ocs_group_agent.user_id
        ocs_ticket.save!
        ocs_ticket.reload
        changes = {}
        changes[:acknowledged_by_id] = [nil, ocs_group_agent.user_id]
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        described_class.new(ep_arg).trigger_ep
        expect(ocs_group_agent.user.reload.ocs_in_sync?). to eq(nil)
      end

      it 'should trigger ocs if acknowledged' do
        ocs_ticket.acknowledged_by_id = ocs_group_agent.user_id
        ocs_ticket.save!
        ocs_ticket.reload
        changes = {}
        changes[:acknowledged_by_id] = [nil, ocs_group_agent.user_id]
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        expect(Oncall::Api::IncidentNotification).to receive(:acknowledge).with(hash_including(timestamp: ep_arg[:timestamp])).and_return(accepted_response)
        described_class.new(ep_arg).trigger_ep
        expect(ocs_group_agent.user.reload.ocs_in_sync?).to be_truthy
      end

      it 'should not trigger ocs if ticket has no group' do
        ticket = ticket_with_no_group_with_responder_groups.ticket
        ticket.ticket_type = TicketConstants::INCIDENT
        ticket.acknowledged_by_id = ocs_group_agent.user_id
        ticket.save!
        ticket.reload
        changes = {}
        changes[:acknowledged_by_id] = [nil, ocs_group_agent.user_id]
        ep_arg = ep_service_arg(ticket, 'update', changes)
        ep_arg[:timestamp] = epoch_time
        expect(Oncall::Api::IncidentNotification).not_to receive(:acknowledge).with(hash_including(timestamp: ep_arg[:timestamp]))
        described_class.new(ep_arg).trigger_ep
      end
    end

    context 'spam scenarios' do
      it 'should trigger ocs if it is changed to spam' do
        expect(Oncall::Api::IncidentNotification).to receive(:clear).and_return(true)
        ep_arg = ep_service_arg(ocs_ticket, 'update', ticket_spam)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if non_ocs ticket with responder_groups changed to spam' do
        expect(Oncall::Api::IncidentNotification).to receive(:clear).and_return(true)
        ep_arg = ep_service_arg(non_ocs_ticket_with_responder_groups.ticket, 'update', ticket_spam)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs if non ocs ticket with no responder_groups changed to spam' do
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', ticket_spam)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end
    end

    context 'ticket type' do
      it 'should trigger ocs if ticket changed to service request' do
        expect(Oncall::Api::IncidentNotification).to receive(:clear).and_return(true)
        ocs_ticket.ticket_type = 'Service Request'
        ocs_ticket.save!
        ep_arg = ep_service_arg(ocs_ticket, 'update', incident_to_service_request)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if non_ocs ticket with responder_groups changed to service request' do
        expect(Oncall::Api::IncidentNotification).to receive(:clear).and_return(true)
        ticket = non_ocs_ticket_with_responder_groups.ticket
        ticket.ticket_type = 'Service Request'
        ticket.save!
        ep_arg = ep_service_arg(ticket, 'update', incident_to_service_request)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if ticket promoted to MI', ocs: true do
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
        ep_arg = ep_service_arg(ocs_ticket, 'update', incident_to_mi)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs if MI demoted to incident', ocs: true do
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).and_return(true)
        ep_arg = ep_service_arg(ocs_mi, 'update', mi_to_incident)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should not trigger ocs if non-ocs ticket is promoted to MI', ocs: true do
        ep_arg = ep_service_arg(non_ocs_mi, 'update', incident_to_mi)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end

      it 'should not trigger ocs if ocs if non-ocs MI demoted to incident', ocs: true do
        ep_arg = ep_service_arg(non_ocs_mi, 'update', mi_to_incident)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(nil)
      end
    end

    context 'workspace' do
      it 'should trigger ocs to destroy notifications if workspace_is being changed along with group to non-ocs' do
        changes = { workspace_id: [2, 3] , group_id: [ocs_group.id, non_ocs_group.id]}
        ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
        described_class.new(ep_arg).trigger_ep
      end

      it 'should trigger ocs and call destroy if incident assigned to another workspace and non ocs group from ocs group in previous workspace' do
        begin
          changes = { workspace_id: [2, 3] , group_id: [ocs_group.id, non_ocs_group.id]}
          ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
          expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
          described_class.new(ep_arg).trigger_ep
        end
      end

      it 'should trigger ocs and call destroy for responders also if incident assigned to another workspace and non ocs group from ocs group in previous workspace' do
        begin
          changes = { workspace_id: [2, 3] , group_id: [ocs_group.id, non_ocs_group.id]}
          ep_arg = ep_service_arg(non_ocs_ticket_with_responder_groups.ticket, 'update', changes)
          expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
          described_class.new(ep_arg).trigger_ep
        end
      end

      it 'should trigger ocs and call reassign if incident assigned to another workspace and ocs group from ocs group in previous workspace' do
        begin
          changes = { workspace_id: [2, 3], group_id: [another_ocs_group.id, ocs_group.id] }
          ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
          expect(Oncall::Api::IncidentNotification).to receive(:reassign).once.and_return(true)
          described_class.new(ep_arg).trigger_ep
        end
      end

      it 'should trigger ocs and call reassign if incident assigned to another workspace and ocs group and responder from ocs group in previous workspace' do
        begin
          changes = { workspace_id: [2, 3] , responder_id: [nil, ocs_group_agent.user_id], group_id: [ another_ocs_group.id, ocs_group.id]}
          ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
          ep_arg[:timestamp] = epoch_time
          args = start_args(ocs_ticket, ocs_group.ocs_schedule_id)
          args[:old_schedule_id] = [another_ocs_group.ocs_schedule_id]
          args[:old_user_id] = []
          args[:query_params] = { trigger_notification: false }
          args[:timestamp] = ep_arg[:timestamp]
          expect(Oncall::Api::IncidentNotification).to receive(:reassign).with(args).once
          described_class.new(ep_arg).trigger_ep
        end
      end

      it 'should trigger ocs and call reassign and destroy old responders if incident assigned to another workspace and ocs group and responder from ocs group and responder in previous workspace' do
        begin
          timestamp = epoch_time
          changes = { workspace_id: [2, 3], responder_id: [non_ocs_group_agent.user_id, ocs_group_agent.user_id], group_id: [another_ocs_group.id, ocs_group.id] }
          ep_arg = ep_service_arg(ocs_ticket_with_responder_groups.ticket, 'update', changes)
          ep_arg[:timestamp] = timestamp
          args = start_args(ocs_ticket, ocs_group.ocs_schedule_id)
          args[:old_schedule_id] = [another_ocs_group.ocs_schedule_id, another_ocs_group.ocs_schedule_id]
          args[:old_user_id] = []
          args[:query_params] = { trigger_notification: false }
          args[:timestamp] = timestamp
          expect(Oncall::Api::IncidentNotification).to receive(:reassign).with(args).once
          described_class.new(ep_arg).trigger_ep
        end
      end

      it 'should trigger ocs and call destroy if incident assigned to another workspace with disabled incident ticket type' do
        begin
          changes = { workspace_id: [2, 3], group_id: [another_ocs_group.id, ocs_group.id], ticket_type: ["Incident", "Service Request"] }
          ocs_ticket.ticket_type = 'Service Request'
          ocs_ticket.save!
          expect(Oncall::Api::IncidentNotification).to receive(:destroy).once.and_return(true)
          ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
          described_class.new(ep_arg).trigger_ep
        end
      end

      it 'should trigger ocs and call start if incident assigned to another workspace and ocs group from non ocs group in previous workspace' do
        begin
          changes = { workspace_id: [2, 3] , group_id: [non_ocs_group.id, ocs_group.id] }
          ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
          allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
          expect(Oncall::Api::IncidentNotification).to receive(:start).once.and_return(true)
          described_class.new(ep_arg).trigger_ep
        end
      end

      it 'should not trigger ocs and call start if incident assigned to another workspace and non ocs group from non ocs group in previous workspace' do
        begin
          changes = { workspace_id: [2, 3], group_id: [non_ocs_group.id, non_ocs_group.id] }
          ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
          allow_any_instance_of(Account).to receive(:esm_enhancements_enabled?).and_return(true)
          expect(Oncall::Api::IncidentNotification).not_to receive(:start)
          described_class.new(ep_arg).trigger_ep
        end
      end
    end

    describe 'Other properties changes' do
      it 'should trigger ocs if relevant properties changes if group is present' do
        changes = { urgency: [Faker::Number.number(digits: 2), Faker::Number.number(digits: 2)] }
        ep_arg = ep_service_arg(ocs_ticket, 'update', changes)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if relevant properties changes event if group is absent but ticket responders are present' do
        changes = { urgency: [Faker::Number.number(digits: 2), Faker::Number.number(digits: 2)] }
        ep_arg = ep_service_arg(ticket_with_no_group_with_responder_groups.ticket, 'update', changes)
        allow_any_instance_of(described_class).to receive(:pending_responder_assignment?).and_return(true)
        expect(Oncall::Api::IncidentNotification).to receive(:reassign).once.and_return(true)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end
    end
  end

  describe 'ticket destroy' do
    context 'group scenarios' do
      it 'should trigger ocs if group is nil' do
        ticket = ticket_with_no_group_with_responder_groups.ticket
        expect(Oncall::Api::IncidentNotification).to receive(:clear).and_return(true)
        ep_arg = ep_service_arg(ticket, 'update', ticket_deleted)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if group is not ocs' do
        ticket = non_ocs_ticket_with_responder_groups.ticket
        expect(Oncall::Api::IncidentNotification).to receive(:clear).and_return(true)
        ep_arg = ep_service_arg(ticket, 'update', ticket_deleted)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end

      it 'should trigger ocs if group is ocs' do
        ticket = ocs_ticket_with_responder_groups.ticket
        expect(Oncall::Api::IncidentNotification).to receive(:clear).and_return(true)
        ep_arg = ep_service_arg(ticket, 'update', ticket_deleted)
        result = described_class.new(ep_arg).trigger_ep
        expect(result).to eq(true)
      end
    end
  end

  describe 'ticket delete from trash' do
    it 'should trigger ocs and destroy all responder_groups' do
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      ep_arg = ep_service_arg(ticket_with_no_group_with_responder_groups.ticket, 'destroy', nil)
      ep_arg[:groups_to_destroy] = [{
        schedule_id: another_ocs_group.ocs_schedule_id,
        responder_group: true
      }]
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end

    it 'should trigger ocs and destroy all responder_groups and assigned group' do
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      ep_arg = ep_service_arg(ocs_ticket_with_responder_groups.ticket, 'destroy', nil)
      ep_arg[:groups_to_destroy] = [
        {
        schedule_id: ocs_group.ocs_schedule_id,
        responder_group: false
        },
        {
          schedule_id: another_ocs_group.ocs_schedule_id,
          responder_group: true
        }
      ]
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end

    it 'should trigger ocs and destroy all responder_groups with responder groups to destroy and assigned group' do
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      ep_arg = ep_service_arg(ocs_ticket_with_responder_groups.ticket, 'destroy', nil)
      ep_arg[:responders_to_destroy] = {
        group: [
          {
            schedule_id: ocs_group.ocs_schedule_id,
            responder_group: false
          },
          {
            schedule_id: another_ocs_group.ocs_schedule_id,
            responder_group: true
          }
        ],
        user: [
          {
            user_id: ocs_group_agent.user_id,
            responder_group: false
          }
        ]
      }
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end

    it 'should trigger ocs and destroy assigned ocs group' do
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      ep_arg = ep_service_arg(ocs_ticket, 'destroy', nil)
      ep_arg[:groups_to_destroy] = [{
        schedule_id: ocs_group.ocs_schedule_id,
        responder_group: false
      }]
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end
  end

  describe 'Group deletion' do
    it 'should trigger ocs if the ticket group is deleted' do
      ep_arg = {
        incident_id: non_ocs_ticket.id,
        transaction_type: 'update',
        changes: { group_id: [non_ocs_group.id, nil] },
        del_gp_sch_id: 1
      }
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end

    it 'should trigger ocs if ticket has responder' do
      ep_arg = {
        incident_id: non_ocs_ticket_with_responder_groups.ticket.id,
        transaction_type: 'destroy',
        resp_schedule_id: another_ocs_group.ocs_schedule_id,
      }
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end
  end

  describe 'create ticket_responders' do

    it 'should trigger ocs and start the notifications' do
      ep_arg = {
        incident_id: ocs_ticket.id,
        transaction_type: 'update',
        changes: {
          ticket_responders: {
            added: [
              {id: ocs_group.id, name: ocs_group.name},
              {id: another_ocs_group.id, name: ocs_group.name}
            ]
          }
        }
      }
      expect(Oncall::Api::IncidentNotification).to receive(:start).and_return(true)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end

    it 'should trigger ocs and start the notifications for individual responders' do
      ep_arg = {
        incident_id: ocs_ticket.id,
        transaction_type: 'update',
        changes: {
          ticket_responders: {
            added: [
              { id: ocs_group_agent.user_id, name: ocs_group_agent.name, type: 'user' }
            ]
          }
        }
      }
      params = described_class.new(ep_arg).send('start_params')
      expect(params[:incident][:notification_group].blank?).to be(true)
      expect(params[:incident][:individual_responders].include?(ocs_group_agent.user_id)).to be(true)
      expect(Oncall::Api::IncidentNotification).to receive(:start).and_return(true)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end
  end

  describe 'ticket workspace changed' do
    it 'destroy responders on type change' do
      changes = { workspace_id: [2, 3], ticket_type: ["Incident", "Service Request"] }
      non_ocs_ticket.ticket_type = 'Service Request'
      non_ocs_ticket.save!
      non_ocs_ticket.ticket_responders.create!(object_id: ocs_group_agent.user_id, object_type: :user)
      ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
      params = described_class.new(ep_arg).send('clear_destroy_all_params')
      expect(params[:incident][:notification_group].include?(nil)).to be(false)
      expect(params[:incident][:individual_responders].include?(ocs_group_agent.user_id)).to be(true)
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(accepted_response)
      described_class.new(ep_arg).trigger_ep
    end

    it 'destroy responders on group unassigned' do
      changes = { workspace_id: [2, 3], group_id: [ocs_group.id, nil] }
      non_ocs_ticket.ticket_responders.create!(object_id: ocs_group_agent.user_id, object_type: :user)
      non_ocs_ticket.ticket_responders.create!(object_id: ocs_group.id, object_type: :group)
      ep_arg = ep_service_arg(non_ocs_ticket, 'update', changes)
      params = described_class.new(ep_arg).send('all_user_as_params')
      expect(params.include?(ocs_group_agent.user_id)).to be(true)
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(accepted_response)
      described_class.new(ep_arg).trigger_ep
    end
  end

  describe 'Group update' do
    it 'should trigger ocs if OCS is detached from the group' do
      ep_arg = {
        incident_id: non_ocs_ticket.id,
        transaction_type: 'destroy',
        del_gp_sch_id: 1
      }
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end
  end

  describe 'transaction type' do
    it 'skip trigger ep when invalid transaction' do
      ep_arg = {
        incident_id: non_ocs_ticket.id,
        transaction_type: 'invalid',
      }
      expect(described_class).not_to receive(:trigger_ep_actions_on_create)
      expect(described_class).not_to receive(:trigger_ep_actions_on_update)
      expect(described_class).not_to receive(:trigger_ep_actions_on_destroy)
      result = described_class.new(ep_arg).trigger_ep
      expect(!!result).to eq(false)
    end

    it 'group unassigned and the non ocs ticket ticket resolved now' do
      changes = { status: [Ticket::TicketField::TicketStatus::OPEN, Ticket::TicketField::TicketStatus::RESOLVED] }
      ep_arg = {
        incident_id: non_ocs_resolved_ticket.id,
        transaction_type: 'update',
        changes: changes
      }
      incident_not_service = described_class.new(ep_arg);
      allow(incident_not_service).to receive(:ocs_group_unassigned?).and_return(true)
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      result = incident_not_service.trigger_ep
      expect(!!result).to eq(true)
    end

    it 'group unassigned and the ocs_ticket ticket resolved now' do
      changes = { group_id: [nil, ocs_group.id],
                  status: [Ticket::TicketField::TicketStatus::OPEN, Ticket::TicketField::TicketStatus::RESOLVED] }
      ep_arg = {
        incident_id: ocs_resolved_ticket.id,
        transaction_type: 'update',
        changes: changes
      }
      incident_not_service = described_class.new(ep_arg);
      allow(incident_not_service).to receive(:ocs_group_unassigned?).and_return(false)
      expect(Oncall::Api::IncidentNotification).to receive(:destroy).and_return(true)
      result = incident_not_service.trigger_ep
      expect(!!result).to eq(true)
    end

    it 'should trigger ocs start with wrong changes' do
      ep_arg = {
        incident_id: ocs_ticket.id,
        transaction_type: 'update',
        changes: {
          ticket_responders: {
            add: [
              { id: ocs_group.id, name: ocs_group.name },
              { id: another_ocs_group.id, name: ocs_group.name }
            ]
          }
        }
      }
      expect(Oncall::Api::IncidentNotification).to receive(:start).and_return(true)
      result = described_class.new(ep_arg).trigger_ep
      expect(result).to eq(true)
    end
  end
end
