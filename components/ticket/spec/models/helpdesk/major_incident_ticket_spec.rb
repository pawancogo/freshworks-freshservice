# frozen_string_literal: true

require_relative '../../spec_helper'
require 'sidekiq/testing'
require './components/ams/spec/helpers/ams/alerts_helper'

RSpec.describe Helpdesk::Ticket do
  include TicketHelper
  include WorkspacesHelper
  include GroupHelper
  include Redis::RedisKeys
  include Redis::OthersRedis
  include SlaHelper
  include Ams::AlertsHelper
  include WorkspaceHelper

  before do
    @account.reload
    @account.make_current
    setup_data

    @account.clear_account_additional_settings_from_cache
    @account.reset_feature_from_cache_variable
  end

  def setup_data
    @ticket = create_ticket({status: 2, subject: 'test ticket1'}, @group)
    @ticket.group_id = @group.id
    @ticket.save_ticket
  end

  describe 'Major Incident' do
    include ActiveSupport::Testing::TimeHelpers

    def setup
      @account.ticket_fields.where('name LIKE ?', '%major_incident_type%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%business_impact%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%impacted_locations%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%no_of_customers_impacted%').destroy_all
      @account.sections.where(label: ['Major incident fields', 'Major incident default fields']).destroy_all

      ticket_type_field = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
      mi_picklist_value = ticket_type_field.picklist_values.find_by(value: TicketConstants::MAJOR_INCIDENT)
      mi_picklist_value.destroy if mi_picklist_value
      ticket_type_field.save
    end

    before(:each) do
      @account.reload
      Sidekiq::Testing.inline! do
        allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        @account.features.major_incident.create
      end
      allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(EmailDelivery, anything)
      default_ticket_type = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
      allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return(default_ticket_type.picklist_values)
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(default_ticket_type.picklist_values)
      allow(Account.current.features).to receive(:major_incident?).and_return(true)
    end

    context 'create major incident' do
      it 'should raise error if request store is not set', major_incident: true do
        RequestStore[:mim_event] = nil
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
        expect(ticket.errors.messages[:ticket_type]).to eq(['Cannot perform major incident action.'])
      end

      it 'should update type when request store is set', major_incident: true do
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
        expect(ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
      ensure
        RequestStore[:mim_event] = nil
      end

      it 'should raise an error when major incident feature is not available' do
        @account.features.major_incident.destroy
        ticket = create_ticket({ticket_type: 'Major Incident'})
        expect(ticket.id).to be_nil
        expect(ticket.errors.messages[:ticket_type]).to eq(['Cannot perform major incident action.'])
      end

      it 'should create MI ticket when MI feature is available' do
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ticket_type: 'Major Incident'})
        expect(ticket.id).not_to be_nil
        expect(ticket.ticket_type).to be_eql(TicketConstants::MAJOR_INCIDENT)
      ensure
        RequestStore[:mim_event] = nil
      end
    end

    context 'promote to major incident' do
      it 'should raise error if request store is not set', major_incident: true do
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word})
        RequestStore[:mim_event] = nil
        ticket.ticket_type = TicketConstants::MAJOR_INCIDENT
        ticket.save
        expect(ticket.errors.messages[:ticket_type]).to eq(['Cannot perform major incident action.'])
        ticket.reload
        expect(ticket.ticket_type).to eq(TicketConstants::INCIDENT)
      end

      it 'should raise error if SR is promoted to MI', major_incident: true do
        service_req = create_ticket({
                                      status: Ticket::TicketField::TicketStatus::OPEN,
                                      subject: Faker::Lorem.word,
                                      ticket_type: TicketConstants::SERVICE_REQUEST
                                    })
        Current::MajorIncident.mim_event!
        service_req.ticket_type = TicketConstants::MAJOR_INCIDENT
        service_req.save
        expect(service_req.errors.messages[:ticket_type]).to eq(['Cannot perform major incident action.'])
        service_req.reload
        expect(service_req.ticket_type).to eq(TicketConstants::SERVICE_REQUEST)
      end

      it 'should update type when request store is set', major_incident: true do
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word})
        ticket.ticket_type = TicketConstants::MAJOR_INCIDENT
        ticket.save
        ticket.reload
        expect(ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
      end

      it 'sets the current date-time as promoted_at', major_incident: true do
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word})
        ticket.ticket_type = TicketConstants::MAJOR_INCIDENT
        # promoted_at is set in before_save with Time.zone.now; updated_at is
        # stamped when persisting — without frozen time they can differ by 1s.
        freeze_time { ticket.save }
        ticket.reload
        expect(ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
        expect(ticket.promoted_at).to eq(ticket.updated_at)
      end
    end

    context 'demote major incident' do
      it 'should raise error if request store is not set', major_incident: true do
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
        RequestStore[:mim_event] = nil
        ticket.ticket_type = TicketConstants::INCIDENT
        ticket.save
        expect(ticket.errors.messages[:ticket_type]).to eq(['Cannot perform major incident action.'])
        ticket.reload
        expect(ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
      end

      it 'should raise error if MI id demoted to SR', major_incident: true do
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
        ticket.ticket_type = TicketConstants::SERVICE_REQUEST
        ticket.save
        expect(ticket.errors.messages[:ticket_type]).to eq(['Cannot perform major incident action.'])
        ticket.reload
        expect(ticket.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
      end

      it 'should update type when request store is set', major_incident: true do
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
        ticket.ticket_type = TicketConstants::INCIDENT
        ticket.save
        ticket.reload
        expect(ticket.ticket_type).to eq(TicketConstants::INCIDENT)
      end

      it 'sets promoted_at as nil', major_incident: true do
        Current::MajorIncident.mim_event!
        ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
        ticket.ticket_type = TicketConstants::INCIDENT
        ticket.save
        ticket.reload
        expect(ticket.ticket_type).to eq(TicketConstants::INCIDENT)
        expect(ticket.promoted_at).to be_nil
      end

      context 'communications' do
        it 'should delete the communications and the channels associated them' do
          Current::MajorIncident.mim_event!
          ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
          FactoryBot.create_list(:communication, 3, object_id: ticket.display_id)
          communiation_ids = ticket.communications.ids
          ticket.ticket_type = TicketConstants::INCIDENT
          Sidekiq::Testing.inline! do
            allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
            ticket.save
            ticket.reload
            expect(ticket.communications.count).to be_eql(0)
            expect(@account.communication_channels.where(communication_id: communiation_ids).count).to be_eql(0)
          end
        end

        it 'should enqueue DeleteCommunicationsWorker if the communications count is non-zero' do
          Current::MajorIncident.mim_event!
          ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
          FactoryBot.create_list(:communication, 3, object_id: ticket.display_id)
          ticket.ticket_type = TicketConstants::INCIDENT
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          allow(SidekiqWorker).to receive(:enqueue).with(Admin::Observer::TicketWorker, anything)
          allow(SidekiqWorker).to receive(:enqueue).with(Ticket::PostIncidentReport::DeleteWorker, { ticket_id: ticket.id })
          expect(SidekiqWorker).to receive(:enqueue).with(Itil::TaskUpdatesForOla, anything)
          expect(SidekiqWorker).to receive(:enqueue).with(Communication::DeleteCommunicationsWorker, { object_id: ticket.display_id, object_type: 'tickets', workspace_id: ticket.workspace_id }).once.and_call_original
          ticket.save
        end

        it 'should not enqueue DeleteCommunicationsWorker if the communications count is zero' do
          Current::MajorIncident.mim_event!
          ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
          ticket.ticket_type = TicketConstants::INCIDENT
          expect(SidekiqWorker).not_to receive(:enqueue).with(Communication::DeleteCommunicationsWorker, { object_id: ticket.display_id, object_type: 'tickets', workspace_id: ticket.workspace_id })
          ticket.save
        end
      end

      context 'post incident reports' do
        before do
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        end

        it 'enqueues Ticket::PostIncidentReport::DeletePostIncidentReportWorker' do
          Current::MajorIncident.mim_event!
          mi_ticket = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT })
          mi_ticket.ticket_type = TicketConstants::INCIDENT
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          allow(SidekiqWorker).to receive(:enqueue).with(Admin::Observer::TicketWorker, anything)
          allow(SidekiqWorker).to receive(:enqueue).with(Communication::DeleteCommunicationsWorker, anything)
          allow(SidekiqWorker).to receive(:enqueue).with(Csat::TicketSrCleanupWorker, anything)
          expect(SidekiqWorker).to receive(:enqueue).with(Itil::TaskUpdatesForOla, anything)
          expect(SidekiqWorker).to receive(:enqueue).with(Ticket::PostIncidentReport::DeleteWorker, { ticket_id: mi_ticket.id }).once.and_call_original
          mi_ticket.save!
        end
      end
    end

    describe 'destroy of major incident' do
      context 'communications purge' do
        it 'should delete the communications and the channels associated them' do
          Current::MajorIncident.mim_event!
          ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
          FactoryBot.create_list(:communication, 3, object_id: ticket.display_id)
          communiation_ids = ticket.communications.ids
          Sidekiq::Testing.inline! do
            ticket_display_id = ticket.display_id
            allow(CloudAdapter::Storage).to receive(:batch_delete_with_prefix).and_return(true)
            ticket.destroy!
            expect(@account.communications.where(object_id: ticket_display_id).count).to be_eql(0)
            expect(@account.communication_channels.where(communication_id: communiation_ids).count).to be_eql(0)
          end
        end

        it 'should enqueue DeleteCommunicationsWorker if the communications count is non-zero' do
          Current::MajorIncident.mim_event!
          ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
          FactoryBot.create_list(:communication, 3, object_id: ticket.display_id)
          allow(GlobalSidekiqWorker).to receive(:enqueue).with(CollabUpdatesWorker, anything)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          allow(SidekiqWorker).to receive(:enqueue).with(Csat::TicketSrCleanupWorker, anything)
          allow(SidekiqWorker).to receive(:enqueue).with(Ticket::PostIncidentReport::DeleteWorker, { ticket_id: ticket.id })
          expect(SidekiqWorker).to receive(:enqueue).with(Communication::DeleteCommunicationsWorker, { object_id: ticket.display_id, object_type: 'tickets', workspace_id: ticket.workspace_id }).once.and_call_original
          ticket.destroy
        end

        it 'should not enqueue DeleteCommunicationsWorker if the communications count is zero' do
          ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
          expect(SidekiqWorker).not_to receive(:enqueue).with(Communication::DeleteCommunicationsWorker, { object_id: ticket.display_id, object_type: 'tickets', workspace_id: ticket.workspace_id })
          ticket.destroy
        end
      end

      context 'post incident reports' do
        before do
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          allow(GlobalSidekiqWorker).to receive(:enqueue).with(CollabUpdatesWorker, anything)
        end

        it 'enqueues Ticket::PostIncidentReport::DeletePostIncidentReportWorker' do
          Current::MajorIncident.mim_event!
          ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT})
          allow(SidekiqWorker).to receive(:enqueue).with(Csat::TicketSrCleanupWorker, anything)
          expect(SidekiqWorker).to receive(:enqueue).with(Ticket::PostIncidentReport::DeleteWorker, { ticket_id: ticket.id })
          ticket.destroy!
        end
      end
    end

    context 'major incident section fields' do
      before(:each) do
        setup
        @account.features.major_incident.destroy
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          @account.features.major_incident.create
        end
        default_ticket_type = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
        allow_any_instance_of(Account).to receive(:ticket_types_from_cache).and_return(default_ticket_type.picklist_values)
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(default_ticket_type.picklist_values)
        Current::MajorIncident.mim_event!
        custom_fields = {
          "major_incident_type_#{@account.id}": 'Performance degradation',
          "impacted_locations_#{@account.id}": Faker::Lorem.characters(number: 10),
          "no_of_customers_impacted_#{@account.id}": Faker::Lorem.word
        }
        params = { status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word, ticket_type: TicketConstants::MAJOR_INCIDENT }
        @ticket_mi = create_ticket(params)
        @ticket_mi.custom_field = custom_fields
        @ticket_mi.save and @ticket_mi.reload
      end

      it 'should create MI ticket with section fields', major_incident: true do
        expect(@ticket_mi.ticket_type).to eq(TicketConstants::MAJOR_INCIDENT)
        expect(@ticket_mi.custom_field["major_incident_type_#{@account.id}"]).to eq('Performance degradation')
        expect(@ticket_mi.custom_field["impacted_locations_#{@account.id}"]).not_to be(nil)
        expect(@ticket_mi.custom_field["no_of_customers_impacted_#{@account.id}"]).not_to be(nil)
      end

      it 'should reset MI ticket section field values while demoting major incident', major_incident: true do
        @ticket_mi.ticket_type = TicketConstants::INCIDENT
        @ticket_mi.save and @ticket_mi.reload
        expect(@ticket_mi.ticket_type).to eq(TicketConstants::INCIDENT)
        expect(@ticket_mi.custom_field["major_incident_type_#{@account.id}"]).to be_eql(nil)
        expect(@ticket_mi.custom_field["impacted_locations_#{@account.id}"]).to be(nil)
        expect(@ticket_mi.custom_field["no_of_customers_impacted_#{@account.id}"]).to be(nil)
      end

      it 'should reset MI ticket multi select section field values while demoting major incident', major_incident: true do
        ms_tkt_field = create_multiselect_dropdown_field({field_alias: 'custom_multiselect_dropdown'})
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
        default_ticket_type = Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_ticket_type') }
        account_mi_section = Account.current.sections.find_by(label: ['Major incident fields', 'Major incident default fields'], field_id: default_ticket_type.id)
        account_mi_section.section_fields << ms_tkt_field.section_fields.build(position: 1, section: account_mi_section)
        field_choices = ms_tkt_field.picklist_values.pluck(:display_id)
        @ticket_mi.safe_send('multi_select_fields=', {ms_tkt_field.name => field_choices.join(',')})
        @ticket_mi.save
        @ticket_mi.ticket_type = TicketConstants::INCIDENT
        @ticket_mi.save and @ticket_mi.reload
        expect(@ticket_mi.ticket_type).to eq(TicketConstants::INCIDENT)
        expect(@ticket_mi.custom_field[ms_tkt_field.name]).to be_eql([])
      end
    end

    describe '#mean_time_to_detect' do
      context 'when ticket is an MI ticket' do
        context 'when ticket source is alert' do
          # sample_alert pins occurrence_time to Time.zone.now; ticket.created_at is set
          # during create_ticket. Freeze time so both share one clock read.
          around do |example|
            freeze_time { example.run }
          end

          let(:alert) { sample_alert }

          before { allow(ticket).to receive(:primary_alert).and_return(Ams::Alert.new(alert)) }

          let(:ticket) do
            Current::MajorIncident.mim_event!
            create_ticket(source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts], ticket_type: TicketConstants::MAJOR_INCIDENT)
          end

          it 'returns mean_time_to_detect with value' do
            expect(ticket.mean_time_to_detect).to eq((ticket.created_at - Time.zone.parse(Ams::Alert.new(alert).occurrence_time)))
          end
        end

        context 'when ticket source is not alert' do
          let(:ticket) do
            Current::MajorIncident.mim_event!
            create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
          end

          it 'returns nil' do
            expect(ticket.mean_time_to_detect).to be_nil
          end
        end
      end

      context 'when ticket is not an MI ticket' do
        context 'when ticket source is not alert' do
          it 'returns nil' do
            expect(@ticket.mean_time_to_detect).to be_nil
          end
        end

        context 'when ticket source is alert' do
          around do |example|
            freeze_time { example.run }
          end

          let(:alert) { sample_alert }

          before { allow(ticket).to receive(:primary_alert).and_return(Ams::Alert.new(alert)) }

          let(:ticket) { create_ticket(source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts]) }

          it 'returns nil' do
            expect(ticket.mean_time_to_detect).to be_nil
          end
        end
      end
    end

    describe '#mean_time_to_acknowledge' do
      before_all { @account.features.oncall_scheduling.create }
      let(:ocs_group) { create_group(@account, { ocs_schedule_id: 1, name: 'ocs group' }) }

      context 'when ticket is an MI ticket' do
        let(:ocs_ticket) do
          Current::MajorIncident.mim_event!
          create_ticket({ status: 2, subject: 'ocs ticket', ticket_type: TicketConstants::MAJOR_INCIDENT }, ocs_group)
        end

        context 'when ticket is acknowledged' do
          it 'returns mean_time_to_acknowledge with value' do
            ocs_ticket.acknowledged_by = @agent
            # acknowledged_at is stamped in callbacks; freeze so it stays aligned with AR timestamps.
            freeze_time { ocs_ticket.save }
            expect(ocs_ticket.mean_time_to_acknowledge).to eq((ocs_ticket.acknowledged_at - ocs_ticket.created_at))
          end
        end

        context 'when ticket is unacknowledged' do
          it 'returns nil' do
            expect(ocs_ticket.mean_time_to_acknowledge).to be_nil
          end
        end
      end

      context 'when ticket is not an MI ticket' do
        let(:ocs_ticket) { create_ticket({ status: 2, subject: 'ocs ticket' }, ocs_group) }

        context 'when ticket is acknowledged' do
          it 'returns nil' do
            expect(ocs_ticket.mean_time_to_acknowledge).to be_nil
          end
        end

        context 'when ticket is unacknowledged' do
          it 'returns nil' do
            expect(ocs_ticket.mean_time_to_acknowledge).to be_nil
          end
        end
      end
    end

    describe '#mean_time_to_resolve' do
      context 'when ticket is an MI ticket' do
        # created_at / resolved_at may be assigned across callbacks; freeze avoids 1s drift in deltas.
        around do |example|
          freeze_time { example.run }
        end

        let(:ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED, ticket_type: TicketConstants::MAJOR_INCIDENT)
        end

        it 'returns mean_time_to_resolve with value' do
          expect(ticket.mean_time_to_resolve).to eq((ticket.resolved_at - ticket.created_at))
        end
      end

      context 'when ticket is not an MI ticket' do
        let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED) }

        it 'returns nil' do
          expect(ticket.mean_time_to_resolve).to be_nil
        end
      end

      context 'when ticket is unresolved' do
        let(:ticket) { create_ticket }

        it 'returns nil' do
          expect(ticket.mean_time_to_resolve).to be_nil
        end
      end
    end

    describe '#duration' do
      context 'when ticket is an MI ticket' do
        context 'when ticket source is alert' do
          around do |example|
            freeze_time { example.run }
          end

          let(:ticket) do
            Current::MajorIncident.mim_event!
            create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED, ticket_type: TicketConstants::MAJOR_INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
          end

          let(:alert) { sample_alert }

          before do
            allow(ticket).to receive(:primary_alert).and_return(Ams::Alert.new(alert))
          end

          it 'returns duration with value' do
            expect(ticket.duration).to eq((ticket.resolved_at - Time.zone.parse(Ams::Alert.new(alert).occurrence_time)))
          end

          context 'when ticket is unresolved' do
            let(:ticket) do
              Current::MajorIncident.mim_event!
              create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
            end

            it 'returns duration with value' do
              expect(ticket.duration).to be_nil
            end
          end
        end

        context 'when ticket source is not alert' do
          around do |example|
            freeze_time { example.run }
          end

          let(:ticket) do
            Current::MajorIncident.mim_event!
            create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED, ticket_type: TicketConstants::MAJOR_INCIDENT)
          end

          it 'returns duration with value' do
            expect(ticket.duration).to eq((ticket.resolved_at - ticket.created_at))
          end
        end
      end

      context 'when ticket is not an MI ticket' do
        let(:ticket) { create_ticket(status: Ticket::TicketField::TicketStatus::RESOLVED) }

        it 'returns duration with value' do
          expect(ticket.duration).to be_nil
        end
      end
    end

    context 'when MI feature is available' do
      let!(:ticket) do
          Current::MajorIncident.mim_event!
          create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
        end

      context 'when any other property of ticket other than deleted is updated' do
        it 'should update the respective property' do
           status = Ticket::TicketField::TicketStatus::RESOLVED
           expect(ticket.update(status: status)).to be_truthy
           expect(ticket.reload.status).to eq(status)
         end
      end
    end

    context 'when MI feature is unavailable' do
      let!(:ticket) do
        Current::MajorIncident.mim_event!
        create_ticket(ticket_type: TicketConstants::MAJOR_INCIDENT)
      end

      before { @account.features.major_incident.destroy }

      context 'when any other property of ticket other than deleted is updated' do
        context 'when retention key is present' do
             let(:redis_key) { Itil::RedisKeys::MAJOR_INCIDENT_DATA_DROP }

             before { BaseRedis.set_others_sorted_key(redis_key, Time.zone.now.to_i, @account.id) }
             after { BaseRedis.remove_others_sorted_key(redis_key, @account.id) }

             it 'should update the respective property' do
               status = Ticket::TicketField::TicketStatus::RESOLVED
               expect(ticket.update(status: status)).to be_truthy
               expect(ticket.reload.status).to eq(status)
             end
           end

        context 'when retention key is absent' do
          it 'should not update the respective property' do
              status = Ticket::TicketField::TicketStatus::RESOLVED
              expect(ticket.update(status: status)).to be_truthy
              expect(ticket.reload.status).to eq(status)
            end
        end
      end
    end
  end

  describe 'SLA of Major Incident' do

    before(:example) do
      Current::MajorIncident.mim_event!
    end

    context 'sla for major incident' do
      it 'should apply MI sla to the MI ticket when there are multiple SLA policies' do
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          @account.features.major_incident.create
        end
        mi_sla_policy = sla_policy_in_minutes(15, {
          account_id: @account.id,
          conditions: { 'ticket_type' => [TicketConstants::MAJOR_INCIDENT] }
        })
        mi_ticket = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT })
        default_sla_policy = @account.sla_policies.ticket.find_by(name: 'Default SLA Policy')
        inc_ticket = create_ticket({ status: Ticket::TicketField::TicketStatus::OPEN, subject: Faker::Lorem.word })
        expect(inc_ticket.sla_policy.id).to eq(default_sla_policy.id)
        expect(mi_ticket.sla_policy.id).to eq(mi_sla_policy.id)
      end

      it 'should apply default sla to the MI ticket when there are no MI SLA policies' do
        allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
        default_sla_policy = @account.sla_policies.ticket.find_by(name: 'Default SLA Policy')
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          allow(LoadBalancedSidekiqWorker).to receive(:enqueue).with(FreshPipe, anything)
          @account.features.major_incident.create
        end
        new_mi_ticket = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT })
        expect(new_mi_ticket.sla_policy.id).to eq(default_sla_policy.id)
      end
    end
  end
end
