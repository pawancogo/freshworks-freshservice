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
  include Redis::RedisKeys
  include Redis::OthersRedis
  include Itil::ItilModuleHelper
  include WorkspacesHelper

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

  describe '#ams_ticket?' do
    context 'for ticket with ticket_type: Incident AND source: alerts,' do
      it 'returns true' do
        test_ticket = create_ticket({ source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
        expect(test_ticket.ams_ticket?).to eql(true)
      end
    end

    context 'for ticket with ticket_type: Major Incident AND source: alerts' do
      it 'returns true' do
        test_ticket = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
        expect(test_ticket.ams_ticket?).to eql(true)
      end
    end

    context 'for ticket with ticket_type as Incident AND source: email' do
      it 'returns false' do
        test_ticket = create_ticket({ source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:email] }, @group)
        expect(test_ticket.ams_ticket?).to eql(false)
      end
    end

    context 'for ticket with ticket_type as Major Incident AND source: email' do
      it 'returns false' do
        test_ticket = create_ticket({ ticket_type: TicketConstants::MAJOR_INCIDENT, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:email] }, @group)
        expect(test_ticket.ams_ticket?).to eql(false)
      end
    end
  end

  describe '#primary_alert' do
    let(:ams_ticket) { create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group) }

    context 'when AMS is not enabled' do
      it 'returns PORO alert instance with nil values' do
        allow(Ams).to receive(:enabled_in_current_account?).and_return(false)
        expect(ams_ticket.primary_alert).to be_instance_of(Ams::Alert)
        alert_attributes_for_wf.each do |field|
          field = 'acknowledged_by_id' if field == 'acknowledged_by'
          expect(ams_ticket.primary_alert.public_send(field)).to be_eql(nil)
        end
      end
    end

    context 'when AMS is enabled' do
      before { allow(Ams).to receive(:enabled_in_current_account?).and_return(true) }

      context 'when ticket source is not alert' do
        it 'returns PORO alert instance with nil values' do
          expect(@ticket.primary_alert).to be_instance_of(Ams::Alert)
          alert_attributes_for_wf.each do |field|
            field = 'acknowledged_by_id' if field == 'acknowledged_by'
            expect(@ticket.primary_alert.public_send(field)).to be_eql(nil)
          end
        end
      end

      context 'when ticket source is alert' do
        it 'returns PORO alert instance with necessary values' do
          test_alert = sample_alert
          allow_any_instance_of(Ams::TicketService).to receive(:primary_alert).and_return(Ams::Alert.new(test_alert))
          alert_attributes_for_wf.each do |field|
            next if %w(additional_info tags created_at occurrence_time acknowledged_by).include? field
            expect(ams_ticket.primary_alert.send(field)).to be_eql(test_alert[field])
          end
        end
      end
    end
  end

  describe 'Ams::UpdateTicketAlertsWorker for ticket callback' do
    context 'when account does not have alert_management feature' do
      before do
        @account.reload
        @agent.reload
        @account.features.alert_management.destroy!
      end

      context 'when retention period is not over yet' do
        before do
          @account.reload
          @agent.reload
          save_alert_config if Ams.account_config.blank?
          @ticket_with_source_alert = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
          Sidekiq::Worker.clear_all
        end

        it 'does not enqueues ams notification job while creating a ticket' do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({ source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
            end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(0)
          end
        end

        it 'enqueues ams notification job while updating a ticket' do
          Sidekiq::Testing.fake! do
            params = { status: ::Ticket::TicketField::TicketStatus::RESOLVED }
            expect do
              @ticket_with_source_alert.update_ticket_attributes(params)
            end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(1)
          end
        end

        it 'enqueues ams notification job while destroying a ticket' do
          Sidekiq::Testing.fake! do
            expect do
              @ticket_with_source_alert.destroy!
            end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(1)
          end
        end
      end

      context 'when the retention period is over' do
        before do
          @account.reload
          @agent.reload
          Config.destroy_alert_management!
          @ticket_with_source_alert = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
          Sidekiq::Worker.clear_all
        end

        it 'does not enqueues ams notification job while creating a ticket' do
          Sidekiq::Testing.fake! do
            expect do
              create_ticket({ source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
            end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(0)
          end
        end

        it 'does not enqueues ams notification job while updating a ticket' do
          Sidekiq::Testing.fake! do
            params = { status: ::Ticket::TicketField::TicketStatus::RESOLVED }
            expect do
              @ticket_with_source_alert.update_ticket_attributes(params)
            end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(0)
          end
        end

        it 'does not enqueues ams notification job while destroying a ticket' do
          Sidekiq::Testing.fake! do
            expect do
              @ticket_with_source_alert.destroy!
            end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(0)
          end
        end
      end
    end

    context 'when account have alert_management feature' do
      before do
        @account.reload
        @agent.reload
        @account.features.alert_management.create
        save_alert_config if Ams.account_config.blank?
        @ticket_with_source_alert = create_ticket({ status: ::Ticket::TicketField::TicketStatus::OPEN, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
        Sidekiq::Worker.clear_all
      end

      it 'does not enqueues ams notification job while creating a ticket' do
        Sidekiq::Testing.fake! do
          expect do
            create_ticket({ source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts] }, @group)
          end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(0)
        end
      end

      it 'enqueues ams notification job while updating a ticket' do
        Sidekiq::Testing.fake! do
          params = { status: ::Ticket::TicketField::TicketStatus::RESOLVED }
          expect do
            @ticket_with_source_alert.update_ticket_attributes(params)
          end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(1)
        end
      end

      it 'enqueues ams notification job while destroying a ticket' do
        Sidekiq::Testing.fake! do
          expect do
            @ticket_with_source_alert.destroy!
          end.to change(Ams::UpdateTicketAlertsWorker.jobs, :size).by(1)
        end
      end
    end
  end
end
