# frozen_string_literal: true

require 'spec_helper'

describe Ticket::TicketRespondersDestroyWorker do
  include TicketHelper
  include GroupHelper
  include WorkspaceHelper

  let(:account) do
    @account.make_current
  end

  let(:ocs_group) do
    create_group(account, { ocs_schedule_id: 1, name: 'ocs group' })
  end

  let(:workspace) { Workspace.primary_workspace }

  let(:esm_ocs_group) do
    create_group(account, { ocs_schedule_id: 1, name: 'ocs group', workspace_id: workspace.id })
  end

  let(:ticket) do
    create_ticket({ status: 2, subject: 'ocs ticket', responder_id: nil, ocs_schedule_id: 1 }, ocs_group)
  end

  let(:esm_ticket) do
    create_ticket({ status: 2, subject: 'ocs ticket', responder_id: nil, ocs_schedule_id: 1 }, esm_ocs_group)
  end

  let(:ocs_group_agent) do
    agent = add_agent_to_account(account, { first_name: 'OCS', last_name: 'Agent',
                                            email: Faker::Internet.email,
                                            active: 1, role: 1
    })
    agent.save!
    ag_grp = AgentGroup.new(user_id: agent.user_id, account_id: account.id, group_id: ocs_group.id)
    ag_grp.save!
    agent
  end

  it 'Job should destroy the ticket responders group, push the central activity and trigger ep' do
    ticket.ticket_responders.create!(object_id: ocs_group.id, account_id: account.id)
    Sidekiq::Testing.disable! do
      fresh_pipe_queue = Sidekiq::Queue.new('to_fresh_pipe_trial')
      ocs_notification_queue = Sidekiq::Queue.new('lightweight_high')
      fresh_pipe_queue.clear
      ocs_notification_queue.clear
      described_class.new.perform({object_id: ocs_group.id, object_name: ocs_group.name, ocs_schedule_id: ocs_group.ocs_schedule_id,
        workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) # non ocs group has ws_id nil
      fresh_pipe_queue.each do |job|
        params = job.args.first['params']
        changes = params['central_changes']
        expect(changes['model_changes']['ticket_responders']['removed']).to be_an_instance_of(Array)
        ticket_responders = changes['model_changes']['ticket_responders']['removed'].first
        expect(ticket_responders['id']).to eq(ocs_group.id)
        expect(ticket_responders['name']).to eq(ocs_group.name)
      end
      ocs_notification_queue.each do |job|
        args = job.args.first
        assert_equal args['incident_id'], ticket.id
        assert_equal args['transaction_type'], 'destroy'
        assert_equal args['resp_schedule_id'], ocs_group.ocs_schedule_id
      end
    end
    expect(ticket.ticket_responders.where(object_id: ocs_group.id).count).to eq(0)
  end

  it 'Job with old params should destroy the ticket responders group, push the central activity and trigger ep' do
    ticket.ticket_responders.create!(object_id: ocs_group.id, account_id: account.id)
    Sidekiq::Testing.disable! do
      fresh_pipe_queue = Sidekiq::Queue.new('to_fresh_pipe_trial')
      ocs_notification_queue = Sidekiq::Queue.new('lightweight_high')
      fresh_pipe_queue.clear
      ocs_notification_queue.clear
      described_class.new.perform({ group_id: ocs_group.id, group_name: ocs_group.name, ocs_schedule_id: ocs_group.ocs_schedule_id,
                                    workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }) # non ocs group has ws_id nil
      fresh_pipe_queue.each do |job|
        params = job.args.first['params']
        changes = params['central_changes']
        expect(changes['model_changes']['ticket_responders']['removed']).to be_an_instance_of(Array)
        ticket_responders = changes['model_changes']['ticket_responders']['removed'].first
        expect(ticket_responders['id']).to eq(ocs_group.id)
        expect(ticket_responders['name']).to eq(ocs_group.name)
      end
      ocs_notification_queue.each do |job|
        args = job.args.first
        assert_equal args['incident_id'], ticket.id
        assert_equal args['transaction_type'], 'destroy'
        assert_equal args['resp_schedule_id'], ocs_group.ocs_schedule_id
      end
    end
    expect(ticket.ticket_responders.where(object_id: ocs_group.id).count).to eq(0)
  end

  it 'Job should destroy the ticket responders users, push the central activity and do not trigger ep' do
    ticket.ticket_responders.create!(object_id: ocs_group_agent.user_id, account_id: account.id, object_type: :user)
    Sidekiq::Testing.disable! do
      fresh_pipe_queue = Sidekiq::Queue.new('to_fresh_pipe_trial')
      ocs_notification_queue = Sidekiq::Queue.new('lightweight_high')
      fresh_pipe_queue.clear
      ocs_notification_queue.clear
      described_class.new.perform({ object_id: ocs_group_agent.user_id, object_name: ocs_group_agent.name,
                                    workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, object_type: :user }) # non ocs group has ws_id nil
      fresh_pipe_queue.each do |job|
        params = job.args.first['params']
        changes = params['central_changes']
        expect(changes['model_changes']['ticket_responders']['removed']).to be_an_instance_of(Array)
        ticket_responders = changes['model_changes']['ticket_responders']['removed'].first
        expect(ticket_responders['id']).to eq(ocs_group_agent.user_id)
        expect(ticket_responders['name']).to eq(ocs_group_agent.name)
      end
      ocs_notification_queue.each do |job|
        args = job.args.first
        assert_equal args['incident_id'], ticket.id
        assert_equal args['transaction_type'], 'destroy'
        assert_equal args['resp_schedule_id'], ocs_group.ocs_schedule_id
      end
    end
    expect(ticket.ticket_responders.where(object_id: ocs_group.id).count).to eq(0)
  end

  context 'with esm accounts' do
    context 'when group workspace is archived' do
      it 'should not trigger ep' do
        allow_any_instance_of(Workspace).to receive(:enqueue_delete_job).and_return(nil)
        workspace.update(state: Workspace::WORKSPACE_STATE[:archived])
        expect(SidekiqWorker).not_to receive(:enqueue).with(Ocs::IncidentNotificationsWorker, any_args)
        described_class.new.perform({ group_id: Faker::Number.number(digits: 10), group_name: Faker::Name.name, ocs_schedule_id: Faker::Number.number(digits: 10), workspace_id: workspace.display_id })
      end
    end

    context 'when group workspace is deleted' do
      it 'should not trigger ep' do
        expect(SidekiqWorker).not_to receive(:enqueue).with(Ocs::IncidentNotificationsWorker, any_args)
        described_class.new.perform({ group_id: esm_ocs_group.id, group_name: esm_ocs_group.name, ocs_schedule_id: esm_ocs_group.ocs_schedule_id, workspace_id: Faker::Number.number(digits: 10) })
      end
    end
  end

end
