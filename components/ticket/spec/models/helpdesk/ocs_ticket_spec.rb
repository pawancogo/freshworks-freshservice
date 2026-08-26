# frozen_string_literal: true

require_relative '../../spec_helper'
require 'sidekiq/testing'
require './components/ams/spec/helpers/ams/configs_helper'
require './components/ams/spec/helpers/ams/alerts_helper'

RSpec.describe Helpdesk::Ticket do
  include TicketHelper
  include Ams::ConfigsHelper
  include Ams::AlertsHelper
  include GroupHelper
  include NoteHelper
  include Redis::RedisKeys
  include Redis::OthersRedis
  include Import::CustomField
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Catalog::ItemHelper
  include Itil::ItilModuleHelper
  include WorkspacesHelper
  include SlaHelper
  include Ticket::TicketFieldsTestHelper

  before do
    @account.reload
    @account.make_current
    setup_data
    @new_agent = add_agent_to_account(@account, {first_name: 'testing', last_name: 'lname',
                                                 email: Faker::Internet.email,
                                                 active: 1, role: 4,
                                                 group_id: @group.id})
    @new_agent.save!

    @new_ticket = create_ticket({status: 2}, @group)
    @another_ticket = create_ticket({status: 2}, @group)
    @ticket.responder_id = nil
    @ticket.save(validate: false)
    @new_ticket.responder_id = nil
    @new_ticket.save(validate: false)
    @account.clear_account_additional_settings_from_cache
    @account.reset_feature_from_cache_variable
  end

  def setup_data
    @group = create_group(@account, {ticket_assign_type: 1, name: 'dummy group'})
    @group.ticket_assign_type = 1
    @group.save!

    @agent = add_agent_to_account(@account, {first_name: 'testing2', last_name: 'lname',
                                             email: Faker::Internet.email,
                                             active: 1, role: 1
                                            })
    @agent.save!

    ag_grp = AgentGroup.new(user_id: @agent.user_id , account_id: @account.id, group_id: @group.id)
    ag_grp.save!

    @ticket = create_ticket({status: 2, subject: 'test ticket1'}, @group)
    @ticket.group_id = @group.id
    @ticket.save_ticket
  end

  describe 'ocs ticket' do
    it 'should not assigning tickets to agents in round robin if group is ocs' do
      @account.features.oncall_scheduling.create
      @group.ticket_assign_type.should == Group::TICKET_ASSIGN_TYPE[:round_robin]
      @group.ocs_schedule_id = Faker::Number.number(digits: 6)
      @group.save!
      user_ids = @group.agent_groups.available_agents.map(&:user_id).compact
      set_others_redis_lpush(@group.round_robin_key, user_ids) if user_ids.any?
      @ticket.assign_tickets_to_agents
      expect(@ticket.reload.responder_id).to be_nil
      @group.ocs_schedule_id = nil
      @group.save!
    end
  end

  describe 'OCS Notifications' do
    let(:ocs_group) do
      create_group(@account, { ocs_schedule_id: Faker::Number.number(digits: 6), name: 'ocs group' })
    end

    context 'when ticket is created' do
      context 'when account does not have oncall_scheduling feature' do
        before do
          @account.reload
          Sidekiq::Worker.clear_all
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.features.oncall_scheduling.destroy
        end

        it 'should not enqueue ocs incident notification job', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, @group)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue ocs MI notification job', ocs: true do
          Sidekiq::Testing.fake! do
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            Current::MajorIncident.mim_event!
            expect do
              create_ticket(
                {
                  status: Ticket::TicketField::TicketStatus::OPEN,
                  subject: Faker::Lorem.words(number: 5).join(' '),
                  ticket_type: TicketConstants::MAJOR_INCIDENT
                },
                @group
              )
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          ensure
            @account.features.major_incident.destroy
          end
        end

      end

      context 'when account has oncall_scheduling feature' do
        before do
          @account.reload
          @agent.reload
          Sidekiq::Worker.clear_all
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.features.oncall_scheduling.create
        end

        it 'should not enqueue when group is null', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ')}, nil)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue when ticket is created via import', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' '), import_id: Faker::Number.number(digits: 4)}, nil)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue when ticket is created as spam', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' '), spam: true}, nil)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue when ticket is created as deleted', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' '), deleted: true}, nil)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue if created_at is beyond 5 mins in the past', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' '), created_at: (Time.zone.now - 6.minutes)}, @group)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue if group is not oncall', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, @group)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue when ticket is assigned to agent', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket(
                {
                  status: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample,
                  subject: Faker::Lorem.words(number: 5).join(' '),
                  responder_id: @new_agent.id
                },
                ocs_group
              )
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue when ticket is not active', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket(
                {
                  status: ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample,
                  subject: Faker::Lorem.words(number: 5).join(' ')
                },
                ocs_group
              )
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should enqueue if group is oncall, not assigned and active', ocs: true do
          Sidekiq::Testing.fake! do
            ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' '), responder_id: nil }, ocs_group)
            expect { ticket.save! }.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(ticket.id)
            expect(params['transaction_type']).to eq('create')
            expect(params['changes']['status']).to match_array([1, Ticket::TicketField::TicketStatus::OPEN])
            expect(params['changes']['group_id']).to match_array([nil, ticket.group_id])
            expect(params['changes']['ticket_type']).to match_array([nil, 'Incident'])
          end
        end

        it 'should enqueue MI if group is oncall, not assigned and active', ocs: true do
          Sidekiq::Testing.fake! do
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            Current::MajorIncident.mim_event!
            ticket = create_ticket(
              {
                status: Ticket::TicketField::TicketStatus::OPEN,
                subject: Faker::Lorem.words(number: 5).join(' '),
                ticket_type: TicketConstants::MAJOR_INCIDENT
              },
              ocs_group
            )
            expect { ticket.save! }.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(ticket.id)
            expect(params['transaction_type']).to eq('create')
            expect(params['changes']['status']).to match_array([1, Ticket::TicketField::TicketStatus::OPEN])
            expect(params['changes']['group_id']).to match_array([nil, ticket.group_id])
            expect(params['changes']['ticket_type']).to match_array([nil, TicketConstants::MAJOR_INCIDENT])
          ensure
            @account.features.major_incident.destroy
          end
        end
      end
    end

    context 'when a ticket is updated' do
      context 'when account does not have oncall_scheduling feature' do
        let(:ticket) do
          create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, @group)
        end

        let(:mi) do
          Current::MajorIncident.mim_event!
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              subject: Faker::Lorem.words(number: 5).join(' '),
              ticket_type: TicketConstants::MAJOR_INCIDENT
            },
            ocs_group
          )
        end

        before do
          @account.reload
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.features.oncall_scheduling.destroy
          Sidekiq::Worker.clear_all
        end

        it 'should not enqueue stop notification job', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              ticket.update({ status: Ticket::TicketField::TicketStatus::RESOLVED })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue MI stop notification job', ocs: true do
          Sidekiq::Testing.fake! do
            @account.features.major_incident.destroy
            @account.features.reload
            @account.features.major_incident.create
            expect do
              mi.update({ status: Ticket::TicketField::TicketStatus::RESOLVED })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          ensure
            @account.features.major_incident.destroy
          end
        end

        it 'should not enqueue stop incident_notification job when responder_groups are enabled', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              ticket.update({ status: Ticket::TicketField::TicketStatus::RESOLVED })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end
      end
      context 'when account has oncall_scheduling feature' do
        before do
          @account.reload
          @agent.reload
          Sidekiq::Worker.clear_all
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.features.oncall_scheduling.create
        end

        let(:ticket_with_no_group) do
          create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, nil)
        end
        let(:non_ocs_ticket) do
          create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, @group)
        end
        let(:ocs_ticket) do
          create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, ocs_group)
        end

        let(:ocs_mim_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              subject: Faker::Lorem.words(number: 5).join(' '),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
              ticket_type: TicketConstants::MAJOR_INCIDENT
            }, ocs_group)
        end

        let(:non_ocs_mim_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              subject: Faker::Lorem.words(number: 5).join(' '),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
              ticket_type: TicketConstants::MAJOR_INCIDENT
            }, @group)
        end

        it 'should not enqueue if group is nil before and after update', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              ticket_with_no_group.update({ subject: 'updated subject' })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue if group is nil before and non-ocs after update', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              ticket_with_no_group.update_ticket_attributes({ group_id: @group.id })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue if group is not ocs before and after update', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              another_group = create_group(@account, { name: 'another dummy group' })
              non_ocs_ticket.update_ticket_attributes({ group_id: another_group.id })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should enqueue ticket if group is ocs before update', ocs: true do
          Sidekiq::Testing.fake! do
            tkt = ocs_ticket
            previous_group_id = tkt.group_id
            Sidekiq::Worker.clear_all # this is required to clear job queued at the back of creating ocs_ticket.
            expect do
              tkt = @account.tickets.find(tkt.id)
              tkt.update({group_id: @group.id})
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(tkt.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['group_id']).to match_array([previous_group_id, tkt.group_id])
          end
        end

        it 'should enqueue MI if group is ocs before update', ocs: true do
          Sidekiq::Testing.fake! do
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            tkt = ocs_mim_ticket
            previous_group_id = tkt.group_id
            Sidekiq::Worker.clear_all # this is required to clear job queued at the back of creating ocs_ticket.
            expect do
              tkt = @account.tickets.find(tkt.id)
              tkt.update({group_id: @group.id})
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(tkt.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['group_id']).to match_array([previous_group_id, tkt.group_id])
          ensure
            @account.features.major_incident.destroy
          end
        end

        it 'should enqueue ticket to notifications if group is ocs group', ocs: true do
          Sidekiq::Testing.fake! do
            ticket = non_ocs_ticket
            previous_group_id = non_ocs_ticket.group_id
            expect do
              ticket.update({group_id: ocs_group.id})
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(ticket.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['status']).to match_array([1, Ticket::TicketField::TicketStatus::OPEN])
            expect(params['changes']['group_id']).to match_array([previous_group_id, ticket.group_id])
            expect(params['changes']['ticket_type']).to match_array([nil, 'Incident'])
          end
        end

        it 'should enqueue MI to notifications if group is ocs group', ocs: true do
          Sidekiq::Testing.fake! do
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            ticket = non_ocs_mim_ticket
            previous_group_id = non_ocs_mim_ticket.group_id
            expect do
              ticket.update({group_id: ocs_group.id})
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(ticket.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['group_id']).to match_array([previous_group_id, ticket.group_id])
          ensure
            @account.features.major_incident.destroy
          end
        end

        it 'should enqueue to notifications if marked as spam on an oncall ticket', ocs: true do
          Sidekiq::Testing.fake! do
            tkt = ocs_ticket
            Sidekiq::Worker.clear_all # this is required to clear job queued at the back of creating ocs_ticket.
            expect do
              tkt.update(spam: true)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(tkt.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['status']).to match_array([1, Ticket::TicketField::TicketStatus::OPEN])
            expect(params['changes']['group_id']).to match_array([nil, tkt.group_id])
            expect(params['changes']['ticket_type']).to match_array([nil, 'Incident'])
          end
        end
      end
      context 'when priority changed' do
        before do
          @account.reload
          @agent.reload
          Sidekiq::Worker.clear_all
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.features.oncall_scheduling.create
        end

        let(:ticket_with_no_group) do
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              subject: Faker::Lorem.words(number: 5).join(' '),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
            }, nil)
        end
        let(:non_ocs_ticket) do
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              subject: Faker::Lorem.words(number: 5).join(' '),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
            }, @group)
        end
        let(:ocs_ticket) do
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              subject: Faker::Lorem.words(number: 5).join(' '),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
            }, ocs_group)
        end

        let(:mi_with_no_group) do
          Current::MajorIncident.mim_event!
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              ticket_type: TicketConstants::MAJOR_INCIDENT,
              subject: Faker::Lorem.words(number: 5).join(' '),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
            }, nil)
        end
        let(:non_ocs_mi) do
          Current::MajorIncident.mim_event!
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              ticket_type: TicketConstants::MAJOR_INCIDENT,
              subject: Faker::Lorem.words(number: 5).join(' '),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
            }, @group)
        end
        let(:ocs_mi) do
          Current::MajorIncident.mim_event!
          create_ticket(
            {
              status: Ticket::TicketField::TicketStatus::OPEN,
              ticket_type: TicketConstants::MAJOR_INCIDENT,
              subject: Faker::Lorem.words(number: 5).join(' '),
              priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
            }, ocs_group)
        end

        it 'should not enqueue to notifications worker if ticket group is nil or non-ocs group', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              ticket_with_no_group.update({ priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] })
              non_ocs_ticket.update({ priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue notifications if MI group is nil or non-ocs group', ocs: true do
          Sidekiq::Testing.fake! do
            expect do
              Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
              mi_with_no_group.update({ priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] })
              non_ocs_mi.update({ priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          ensure
            @account.features.major_incident.destroy
          end
        end

        it 'should enqueue notifications worker if ticket is assigned to an ocs group', ocs: true do
          Sidekiq::Testing.fake! do
            tkt = ocs_ticket
            Sidekiq::Worker.clear_all # this is required to clear job queued at the back of creating ocs_ticket.
            expect do
              tkt.update({ priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(tkt.id)
            expect(params['transaction_type']).to eq('update')
            # expect(params['changes']['priority']).to match_array([1, Ticket::TicketField::TicketStatus::OPEN])
          end
        end

        it 'should enqueue notifications worker if MI is assigned to an ocs group', ocs: true do
          Sidekiq::Testing.fake! do
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            tkt = ocs_mi
            Sidekiq::Worker.clear_all # this is required to clear job queued at the back of creating ocs_ticket.
            expect do
              tkt.update({ priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high] })
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(tkt.id)
            expect(params['transaction_type']).to eq('update')
          ensure
            @account.features.major_incident.destroy
          end
        end
      end
    end

    context 'when ticket type changed to MI / INC' do
      before(:each) do
        @account.reload
        @agent.reload
        @account.clear_account_additional_settings_from_cache
        @account.reset_feature_from_cache_variable
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
          @account.features.oncall_scheduling.create
        end
      end

      before do
        Sidekiq::Worker.clear_all
      end

      let(:ocs_ticket) do
        create_ticket(
          {
            status: Ticket::TicketField::TicketStatus::OPEN,
            subject: Faker::Lorem.words(number: 5).join(' '),
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]
          }, ocs_group)
      end

      let(:ocs_mim_ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(
          {
            status: Ticket::TicketField::TicketStatus::OPEN,
            subject: Faker::Lorem.words(number: 5).join(' '),
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
            ticket_type: TicketConstants::MAJOR_INCIDENT
          }, ocs_group)
      end

      it 'should enqueue notifications if ocs ticket is promoted to MI', ocs: true do
        Sidekiq::Testing.fake! do
          expect do
            Current::MajorIncident.mim_event!
            ocs_ticket.ticket_type = TicketConstants::MAJOR_INCIDENT
            Sidekiq::Worker.clear_all
            ocs_ticket.save # Should enqueue job, but we won't call OCS. Check IncidentNotificationService for details.
          end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
        end
      end

      it 'should enqueue notifications if ocs ticket is demoted to INC', ocs: true do
        Sidekiq::Testing.fake! do
          expect do
            Current::MajorIncident.mim_event!
            ocs_mim_ticket.ticket_type = TicketConstants::INCIDENT
            Sidekiq::Worker.clear_all
            ocs_ticket.save
          end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
        end
      end
    end

    context 'when a ticket is destroyed' do
      let(:non_ocs_ticket) do
        create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, @group)
      end

      let(:ocs_ticket) do
        create_ticket({ ticket_type: TicketConstants::INCIDENT, status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, ocs_group)
      end

      let(:ocs_responder_group) do
        create_group(@account, { ocs_schedule_id: 1, name: 'ocs responder group' })
      end

      let(:ocs_mi) do
        Current::MajorIncident.mim_event!
        create_ticket(
          {
            status: Ticket::TicketField::TicketStatus::OPEN,
            subject: Faker::Lorem.words(number: 5).join(' '),
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
            ticket_type: TicketConstants::MAJOR_INCIDENT
          }, ocs_group)
      end

      let(:non_ocs_mi) do
        Current::MajorIncident.mim_event!
        create_ticket(
          {
            status: Ticket::TicketField::TicketStatus::OPEN,
            subject: Faker::Lorem.words(number: 5).join(' '),
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
            ticket_type: TicketConstants::MAJOR_INCIDENT
          }, @group)
      end

      context 'when account does not have oncall_scheduling feature' do
        before do
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.reload
          Sidekiq::Worker.clear_all
        end

        it 'should not enqueue stop notification job if ticket is destroyed', ocs: true do
          Sidekiq::Testing.fake! do
            ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
            ticket = non_ocs_ticket
            ocs_notification_queue.clear
            expect do
              ticket.destroy
            end.to change(ocs_notification_queue, :size).by(0)
          end
        end

        it 'should not enqueue stop notification job if MI is destroyed', ocs: true do
          Sidekiq::Testing.fake! do
            ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            ticket = non_ocs_mi
            ocs_notification_queue.clear
            expect do
              ticket.destroy
            end.to change(ocs_notification_queue, :size).by(0)
          ensure
            @account.features.major_incident.destroy
          end
        end

      end

      context 'when account has oncall_scheduling feature' do
        before do
          @account.reload
          @agent.reload
          Sidekiq::Worker.clear_all
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.features.oncall_scheduling.create
        end

        it 'should enqueue to notifications if assigned oncall ticket is destroyed without responder_groups', ocs: true do
          Sidekiq::Testing.disable! do
            ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
            ticket = ocs_ticket
            ocs_notification_queue.clear
            ticket.destroy!
            expect(ocs_notification_queue.size).to eq(1)
            ocs_notification_queue.each do |job|
              args = job.args.first
              expect(args['incident_id']).to eq(ticket.id)
              expect(args['transaction_type']).to eq('destroy')
              resp_to_dest = args['responders_to_destroy']['group']
              expect(resp_to_dest.size).to eq(1)
              expect(resp_to_dest.first['schedule_id']).to eq(ocs_group.ocs_schedule_id)
              expect(resp_to_dest.first['responder_group']).to eq(false)
            end
          end
        end

        it 'should enqueue to notifications if assigned oncall MI is destroyed without responder_groups', ocs: true do
          Sidekiq::Testing.disable! do
            ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            ticket = ocs_mi
            ocs_notification_queue.clear
            ticket.destroy
            expect(ocs_notification_queue.size).to eq(1)
            ocs_notification_queue.each do |job|
              args = job.args.first
              expect(args['incident_id']).to eq(ticket.id)
              expect(args['transaction_type']).to eq('destroy')
              expect(args['responders_to_destroy'].size).to eq(2)
              resp_to_dest = args['responders_to_destroy']['group']
              expect(resp_to_dest.first['schedule_id']).to eq(ocs_group.ocs_schedule_id)
              expect(resp_to_dest.first['responder_group']).to eq(false)
            end
          ensure
            @account.features.major_incident.destroy
          end
        end

        it 'should enqueue to notifications if assigned oncall ticket is destroyed with responder groups', ocs: true do
          Sidekiq::Testing.disable! do
            ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
            ticket = ocs_ticket
            ticket.ticket_responders.create(object_id: ocs_responder_group.id)
            ocs_notification_queue.clear
            ticket.destroy
            expect(ocs_notification_queue.size).to eq(1)
            ocs_notification_queue.each do |job|
              args = job.args.first
              expect(args['incident_id']).to eq(ticket.id)
              expect(args['transaction_type']).to eq('destroy')
              resp_to_dest = args['responders_to_destroy']['group']
              expect(resp_to_dest.size).to eq(2)
            end
          end
        end

        it 'should enqueue to notifications if assigned oncall MI is destroyed with responder groups', ocs: true do
          Sidekiq::Testing.disable! do
            ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            ticket = ocs_mi
            ticket.ticket_responders.create(object_id: ocs_responder_group.id)
            ocs_notification_queue.clear
            ticket.destroy
            expect(ocs_notification_queue.size).to eq(1)
            ocs_notification_queue.each do |job|
              args = job.args.first
              expect(args['incident_id']).to eq(ticket.id)
              expect(args['transaction_type']).to eq('destroy')
              expect(args['responders_to_destroy'].size).to eq(2)
            end
          ensure
            @account.features.major_incident.destroy
          end
        end

        it 'should enqueue to notifications if ticket is destroyed with only responder groups', ocs: true do
          Sidekiq::Testing.disable! do
            ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
            ticket = non_ocs_ticket
            ticket.ticket_responders.create(object_id: ocs_responder_group.id)
            ocs_notification_queue.clear
            ticket.destroy
            expect(ocs_notification_queue.size).to eq(1)
            ocs_notification_queue.each do |job|
              args = job.args.first
              expect(args['incident_id']).to eq(ticket.id)
              expect(args['transaction_type']).to eq('destroy')
              resp_to_dest = args['responders_to_destroy']['group']
              expect(resp_to_dest.size).to eq(1)
            end
          end
        end

        it 'should enqueue to notifications if MI is destroyed with only responder groups', ocs: true do
          Sidekiq::Testing.disable! do
            ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            ticket = non_ocs_mi
            ticket.ticket_responders.create(object_id: ocs_responder_group.id)
            ocs_notification_queue.clear
            ticket.destroy
            expect(ocs_notification_queue.size).to eq(1)
            ocs_notification_queue.each do |job|
              args = job.args.first
              expect(args['incident_id']).to eq(ticket.id)
              expect(args['transaction_type']).to eq('destroy')
              resp_to_destroy = args['responders_to_destroy']['group']
              expect(resp_to_destroy.size).to eq(1)
            end
          ensure
            @account.features.major_incident.destroy
          end
        end
      end
    end

    context 'when a ticket is soft deleted' do
      before do
        @account.clear_account_additional_settings_from_cache
        @account.reset_feature_from_cache_variable
        @account.reload
        Sidekiq::Worker.clear_all
      end

      let(:non_ocs_ticket) do
        create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, @group)
      end

      let(:ocs_ticket) do
        create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, ocs_group)
      end

      let(:ocs_responder_group) do
        create_group(@account, { ocs_schedule_id: 1, name: 'ocs responder group' })
      end

      let(:ocs_mi) do
        Current::MajorIncident.mim_event!
        create_ticket(
          {
            status: Ticket::TicketField::TicketStatus::OPEN,
            subject: Faker::Lorem.words(number: 5).join(' '),
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
            ticket_type: TicketConstants::MAJOR_INCIDENT
          }, ocs_group)
      end

      let(:non_ocs_mi) do
        Current::MajorIncident.mim_event!
        create_ticket(
          {
            status: Ticket::TicketField::TicketStatus::OPEN,
            subject: Faker::Lorem.words(number: 5).join(' '),
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
            ticket_type: TicketConstants::MAJOR_INCIDENT
          }, @group)
      end

      context 'when account does not have oncall_scheduling feature' do
        it 'should not enqueue stop notification job if ticket is destroyed', ocs: true do
          Sidekiq::Testing.fake! do
            ticket = non_ocs_ticket
            expect do
              ticket.update(deleted: true)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue stop notification job if MI is destroyed', ocs: true do
          Sidekiq::Testing.fake! do
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            ticket = non_ocs_mi
            expect do
              ticket.update(deleted: true)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          ensure
            @account.features.major_incident.destroy
          end
        end
      end

      context 'when account has oncall_scheduling feature' do
        before_all do
          @account.features.oncall_scheduling.create
        end

        it 'should enqueue to notifications if assigned oncall ticket is soft deleted', ocs: true do
          Sidekiq::Testing.fake! do
            tkt = ocs_ticket
            Sidekiq::Worker.clear_all # this is required to clear job queued at the back of creating ocs_ticket.
            expect do
              tkt.update(deleted: true)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(tkt.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['deleted']).to match_array([false, true])
            expect(params['changes']['group_id']).to match_array([nil, tkt.group_id])
            expect(params['changes']['ticket_type']).to match_array([nil, TicketConstants::INCIDENT])
          end
        end

        it 'should enqueue to notifications if assigned oncall MI is soft deleted', ocs: true do
          Sidekiq::Testing.fake! do
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            tkt = ocs_mi
            Sidekiq::Worker.clear_all # this is required to clear job queued at the back of creating ocs_ticket.
            expect do
              tkt.update(deleted: true)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(tkt.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['deleted']).to match_array([false, true])
            expect(params['changes']['group_id']).to match_array([nil, tkt.group_id])
            expect(params['changes']['ticket_type']).to match_array([nil, TicketConstants::MAJOR_INCIDENT])
          ensure
            @account.features.major_incident.destroy
          end
        end
      end
    end

    context 'when ocs group is deleted' do
      let(:non_ocs_ticket) do
        create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, nil)
      end

      let(:ocs_params) do
        { deleted_group_id: ocs_group.id, del_gp_sch_id: ocs_group.ocs_schedule_id }
      end

      let(:ocs_ticket) do
        create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, ocs_group)
      end

      let(:ocs_mi) do
        Current::MajorIncident.mim_event!
        create_ticket(
          {
            status: Ticket::TicketField::TicketStatus::OPEN,
            subject: Faker::Lorem.words(number: 5).join(' '),
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
            ticket_type: TicketConstants::MAJOR_INCIDENT
          }, ocs_group)
      end

      let(:non_ocs_mi) do
        Current::MajorIncident.mim_event!
        create_ticket(
          {
            status: Ticket::TicketField::TicketStatus::OPEN,
            subject: Faker::Lorem.words(number: 5).join(' '),
            priority: TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent],
            ticket_type: TicketConstants::MAJOR_INCIDENT
          }, @group)
      end

      context 'when account does not have oncall_scheduling feature' do
        before do
          @account.reload
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.features.oncall_scheduling.destroy!
          Sidekiq::Worker.clear_all
        end

        it 'should not enqueue ocs notification job' do
          Sidekiq::Testing.fake! do
            expect do
              non_ocs_ticket.trigger_ep_on_responder_delete(ocs_params)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end
      end

      context 'when account has oncall_scheduling feature' do
        before do
          @account.reload
          @agent.reload
          Sidekiq::Worker.clear_all
          @account.clear_account_additional_settings_from_cache
          @account.reset_feature_from_cache_variable
          @account.features.oncall_scheduling.create
        end

        it 'should not enqueue ocs notification job if agent is assigned', ocs: true do
          non_ocs_ticket.responder_id = @agent.user_id
          non_ocs_ticket.save!
          Sidekiq::Testing.fake! do
            expect do
              non_ocs_ticket.trigger_ep_on_responder_delete(ocs_params)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should not enqueue ocs notification job if ticket is resolved', ocs: true do
          ticket = ocs_ticket
          ticket.status = ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample
          ticket.save!

          Sidekiq::Testing.fake! do
            expect do
              ticket.trigger_ep_on_responder_delete(ocs_params)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(0)
          end
        end

        it 'should enqueue ocs notification job if ticket is not resolved and no agent assigned', ocs: true do
          Sidekiq::Testing.fake! do
            ticket = ocs_ticket
            Sidekiq::Worker.clear_all
            expect do
              ticket.trigger_ep_on_responder_delete(ocs_params)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(ticket.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['group_id']).to match_array([ocs_params[:deleted_group_id], nil])
            expect(params['del_gp_sch_id']).to eq(ocs_params[:del_gp_sch_id])
          end
        end

        it 'should enqueue ocs notification job if MI is not resolved and no agent assigned', ocs: true do
          Sidekiq::Testing.fake! do
            Sidekiq::Testing.inline! do
              allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
              @account.features.major_incident.create
            end
            ticket = ocs_mi
            Sidekiq::Worker.clear_all
            expect do
              ticket.trigger_ep_on_responder_delete(ocs_params)
            end.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
            params = Ocs::IncidentNotificationsWorker.jobs[0]['args'].first
            expect(params['incident_id']).to eq(ticket.id)
            expect(params['transaction_type']).to eq('update')
            expect(params['changes']['group_id']).to match_array([ocs_params[:deleted_group_id], nil])
            expect(params['del_gp_sch_id']).to eq(ocs_params[:del_gp_sch_id])
          ensure
            @account.features.major_incident.destroy
          end
        end
      end
    end
  end

  describe 'acknowledge tickets' do
    let_it_be(:ocs_group) do
      create_group(@account, { ocs_schedule_id: Faker::Number.number(digits: 6), name: Faker::Lorem.word })
    end

    let(:secondary_ocs_group) do
      create_group(@account, { ocs_schedule_id: Faker::Number.number(digits: 6), name: Faker::Lorem.word })
    end

    context 'when account does not have oncall_scheduling feature' do
      it 'should not update the ticket acknowledge fields' do
        @account.reload
        @account.features.oncall_scheduling.destroy
        @account.instance_variable_set(:@oncall_feature_enabled, nil)
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word }, ocs_group)
        ticket.acknowledged_by_id = @agent.user_id
        expect(ticket.save).to be_falsey
        expect(ticket.errors.messages[:acknowledged_by_id]).not_to be_nil
      end
    end

    context 'when account has oncall_scheduling feature' do
      before do
        @account.reload
        @agent.reload
        @account.clear_account_additional_settings_from_cache
        @account.reset_feature_from_cache_variable
        @account.features.oncall_scheduling.create
      end

      it 'should not save when group is null' do
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word }, nil)
        ticket.acknowledged_by_id = @agent.user_id
        expect(ticket.save).to be_falsey
        expect(ticket.errors.messages[:acknowledged_by_id].first).to be_eql(I18n.t('ticket.oncall.invalid_ticket'))
      end

      it 'should not save when group doesnt have oncall schedule' do
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word }, @group)
        ticket.acknowledged_by_id = @agent.user_id
        expect(ticket.save).to be_falsey
        expect(ticket.errors.messages[:acknowledged_by_id].first).to be_eql(I18n.t('ticket.oncall.invalid_ticket'))
      end

      it 'should save when acknowledging an already acknowledged ticket but does not change the acknowledged user' do
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word }, ocs_group)
        new_agent = add_agent_to_account(@account, { first_name: Faker::Lorem.word, last_name: Faker::Lorem.word,
                                                 email: Faker::Internet.email,
                                                 active: 1, role: 4,
                                                 group_id: @group.id })
        ticket.acknowledged_by_id = @agent.user_id
        ticket.save
        ticket.reload
        ticket.acknowledged_by_id = new_agent.user_id
        expect(ticket.save).to be true
        expect(ticket.acknowledged_by_id).to be(@agent.user.id)
      end

      it 'assigns the acknowledged user if responder_id is not present' do
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word }, ocs_group)
        new_agent = add_agent_to_account(@account, { first_name: Faker::Lorem.word, last_name: Faker::Lorem.word,
                                                     email: Faker::Internet.email,
                                                     active: 1, role: 4,
                                                     group_id: ocs_group.id })
        ticket.acknowledged_by_id = new_agent.user_id
        ticket.save
        ticket.reload
        expect(ticket.responder_id).to be(new_agent.user.id)
      end

      it 'should set acknowledged at time and enqueue job to notify ocs' do
        Sidekiq::Worker.clear_all
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, responder_id: nil }, ocs_group)
        expect(ticket.acknowledged_at).to be_nil
        ticket.acknowledged_by_id = @agent.user_id
        expect { ticket.save! }.to change(Ocs::IncidentNotificationsWorker.jobs, :size).by(1)
        ticket.reload
        expect(ticket.acknowledged_at).not_to be_nil
        expect(ticket.acknowledged?)
      end

      it 'should unacknowledge open ticket if group id is changed' do
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, responder_id: nil }, ocs_group)
        ticket.acknowledged_by_id = @agent.user_id
        ticket.save
        ticket.reload
        expect(ticket.acknowledged_by_id).to be_eql(@agent.user_id)
        expect(ticket.acknowledged_at).not_to be_nil
        # preload ticket_status: load_ticket_status only runs when status changes, so delegated active?
        # can be nil on a group-only save and skip before_update :unacknowledge.
        ticket.ticket_status
        ticket.group_id = secondary_ocs_group.id
        expect(ticket.save).to be_truthy
        ticket.reload
        expect(ticket.acknowledged_by_id).to be_nil
        expect(ticket.acknowledged_at).to be_nil
      end

      it 'should not unacknowledge closed ticket if group id is changed' do
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, responder_id: nil }, ocs_group)
        ticket.acknowledged_by_id = @agent.user_id
        ticket.save
        ticket.status = ::Ticket::TicketField::TicketStatus::RESOLVED_STATUSES.sample
        ticket.save
        ticket.reload
        expect(ticket.acknowledged_by_id).to be_eql(@agent.user_id)
        expect(ticket.acknowledged_at).not_to be_nil
        ticket.group_id = secondary_ocs_group
        expect(ticket.save).to be_truthy
        ticket.reload
        expect(ticket.acknowledged_by_id).to be_eql(@agent.user_id)
        expect(ticket.acknowledged_at).not_to be_nil
      end

      it 'should not set responder if it is already present' do
        old_agent = add_agent_to_account(@account, { first_name: Faker::Lorem.word, last_name: Faker::Lorem.word,
                                                 email: Faker::Internet.email,
                                                 active: 1, role: 4,
                                                 group_id: ocs_group.id })
        new_agent = add_agent_to_account(@account, { first_name: Faker::Lorem.word, last_name: Faker::Lorem.word,
                                                 email: Faker::Internet.email,
                                                 active: 1, role: 4,
                                                 group_id: ocs_group.id })
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, responder_id: old_agent.user_id }, ocs_group)
        ticket.acknowledged_by_id = new_agent.user_id
        ticket.save
        ticket.reload
        expect(ticket.responder_id).to be_eql(old_agent.user_id)
      end

      it 'should not set responder if acknowledged user is not part of ticket group' do
        new_agent = add_agent_to_account(@account, { first_name: Faker::Lorem.word, last_name: Faker::Lorem.word,
                                                 email: Faker::Internet.email,
                                                 active: 1, role: 4})
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, responder_id: nil }, ocs_group)
        ticket.acknowledged_by_id = new_agent.user_id
        ticket.save
        ticket.reload
        expect(ticket.responder_id).to be_nil
      end

      it 'should set responder' do
        new_agent = add_agent_to_account(@account, { first_name: Faker::Lorem.word, last_name: Faker::Lorem.word,
                                                 email: Faker::Internet.email,
                                                 active: 1, role: 4,
                                                 group_id: ocs_group.id })
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, responder_id: nil }, ocs_group)
        ticket.acknowledged_by_id = new_agent.user_id
        ticket.save
        ticket.reload
        expect(ticket.responder_id).to be_eql(new_agent.user_id)
      end
    end
  end

  describe 'oncall_responder?' do
    before do
      @account.clear_account_additional_settings_from_cache
      @account.reset_feature_from_cache_variable
      @account.features.oncall_scheduling.create
    end

    let_it_be(:ocs_responder_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs responder group' }) }
    let_it_be(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }) }

    context do 'when the user is not oncall_responder? of the ticket'
               it 'should return false' do
                 expect(ocs_ticket.oncall_responder?(@agent.user)).to be_falsey
                 expect(ocs_ticket.oncall_group_responder?(@agent.user)).to be_falsey
               end
    end

    context 'when the user is oncall_responder? of the ticket' do
      it 'should return true' do
        ocs_ticket.ticket_responders.create(object_id: ocs_responder_group.id) # create responder groups for ticket
        @agent.agent_groups.create(group_id: ocs_responder_group.id)
        expect(ocs_ticket.oncall_responder?(@agent.user)).to be_truthy
        expect(ocs_ticket.oncall_group_responder?(@agent.user)).to be_truthy
      end

      it 'should return false' do
        ocs_ticket.ticket_responders.create(object_id: @agent.id, object_type: :user)
        @agent.agent_groups.create(group_id: ocs_responder_group.id)
        expect(ocs_ticket.oncall_responder?(@agent.user)).to be_falsey
        expect(ocs_ticket.oncall_group_responder?(@agent.user)).to be_falsey
      end
    end
  end

  describe 'ticket_responders' do

    let(:ocs_ticket) do
      create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, ocs_group)
    end

    let(:non_ocs_ticket) do
      create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.words(number: 5).join(' ') }, @group)
    end

    let(:ocs_group) do
      create_group(@account, { ocs_schedule_id: Faker::Number.number(digits: 6), name: 'ocs group' })
    end

    let(:ocs_responder_group) do
      create_group(@account, { ocs_schedule_id: 1, name: 'ocs responder group' })
    end

    context 'when responder group is added to ticket' do
      it 'should add responder' do
        # ocs_notification_queue = Sidekiq::Queue.new('oncall_management_high')
        ticket = ocs_ticket
        ticket.ticket_responders_attributes = { group_ids: [ocs_responder_group.id] }
        ticket.save!
        ticket.reload
        expect(ticket.ticket_responders.count).to eq(1)
      end

      it 'should not add responder if group is not a valid group' do
        ticket = ocs_ticket
        ticket.ticket_responders_attributes = { group_ids: [200] }
        ticket.save
        ticket.reload
        expect(ticket.ticket_responders.count).to eq(0)
      end

      it 'should enqueue oncall notification queue' do
        Sidekiq::Testing.fake! do
          ticket = ocs_ticket
          ticket.ticket_responders_attributes = { group_ids: [ocs_responder_group.id] }
          allow(SidekiqWorker).to receive(:enqueue)
          ticket.save!
          expect(SidekiqWorker).to have_received(:enqueue).with(Ocs::IncidentNotificationsWorker, anything)
          expect(ticket.ticket_responders.count).to eq(1)
        end
      end
    end

    context 'when responder agent is added to the ticket' do
      let(:agent) do
        add_agent_to_account(@account, { first_name: 'testing3', last_name: 'lname',
                                                  email: Faker::Internet.email,
                                                  active: 1, role: 1
        })
      end

      it 'should add responder' do
        ticket = ocs_ticket
        ticket.ticket_responders_attributes = { user_ids: [agent.user.id] }
        ticket.save!
        ticket.reload
        expect(ticket.ticket_responders.count).to eq(1)
      end

      it 'should add responder along with group responder' do
        ticket = ocs_ticket
        ticket.ticket_responders_attributes = { user_ids: [agent.user.id], group_ids: [ocs_responder_group.id] }
        ticket.save!
        ticket.reload
        expect(ticket.ticket_responders.count).to eq(2)
      end

      it 'should enqueue oncall notification queue on adding ticket responders' do
        Sidekiq::Testing.fake! do
          Sidekiq::Testing.inline! do
            ticket = ocs_ticket
            ticket.ticket_responders_attributes = { user_ids: [agent.user.id] }
            allow(SidekiqWorker).to receive(:enqueue)
            ticket.save!
            expect(SidekiqWorker).to have_received(:enqueue).with(Ocs::IncidentNotificationsWorker, anything)
            ticket.reload
            expect(ticket.ticket_responders.count).to eq(1)
          end
        end
      end

      it 'should enqueue oncall notification queue on ticket_destroy' do
        Sidekiq::Testing.fake! do
          Sidekiq::Testing.inline! do
            ticket = non_ocs_ticket
            ticket.ticket_responders_attributes = { user_ids: [agent.user.id] }
            ticket.save!
            allow(SidekiqWorker).to receive(:enqueue)
            ticket.destroy!
            expect(SidekiqWorker).to have_received(:enqueue).with(Ocs::IncidentNotificationsWorker, anything)
          end
        end
      end
    end
  end

end
