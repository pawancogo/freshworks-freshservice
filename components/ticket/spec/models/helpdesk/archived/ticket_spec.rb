# frozen_string_literal: true

require_relative '../../../spec_helper'
require 'sidekiq/testing'
require './components/ams/spec/helpers/ams/configs_helper'
require './components/ams/spec/helpers/ams/alerts_helper'

RSpec.describe Helpdesk::Archived::Ticket, type: :model do
  include TicketHelper
  include Ams::ConfigsHelper
  include Ams::AlertsHelper
  include Ticket::ArchivalHelper
  include Itil::ItilModuleHelper

  let(:account) { @account }
  let(:archived_ticket) { @archived_ticket }

  before do
    @account.reload
    @account.make_current
    @new_agent = add_agent_to_account(@account, {first_name: 'testing', last_name: 'lname',
                                                 email: Faker::Internet.email,
                                                 active: 1, role: 4,
                                                 group_id: @group.id})
    @new_agent.save!
    ticket = create_ticket(status: Ticket::TicketField::TicketStatus::CLOSED, account: @account, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
    stub_archived_lego_record(ticket.id)
    @archived_ticket = @account.archived_tickets.find_by(ticket_id: ticket.id).archived_ticket
    @account.clear_account_additional_settings_from_cache
    @account.reset_feature_from_cache_variable
  end

  describe '#push_archived_dependencies' do
    let(:archived_db_ticket) do
      new_ticket = create_ticket(status: Ticket::TicketField::TicketStatus::CLOSED, account: @account)
      create_task(taskable_id: new_ticket.id, taskable_type: 'Helpdesk::Ticket', user_id: @agent.id)
      stub_archived_lego_record(new_ticket.id)
      @account.archived_tickets.find_by(ticket_id: new_ticket.id)
    end

    context 'when search_migration_enabled? is disabled' do
      before do
        allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(false)
      end

      it 'does not include itil_tasks in dependent_models array' do
        dependent_models = [:notes, :requested_catalog_items]
        dependent_models << :itil_tasks if Itil::ItTask.search_migration_enabled?
        expect(dependent_models).not_to include(:itil_tasks)
      end

      it 'processes notes but not itil_tasks' do
        expect_any_instance_of(Itil::ItTask).not_to receive(:generate_event_id)
        expect_any_instance_of(Itil::ItTask).not_to receive(:remove_es_document)
        expect_any_instance_of(Itil::ItTask).not_to receive(:push_archived_central_payload)

        archived_db_ticket.push_archived_dependencies
      end
    end

    context 'when search_migration_enabled? is enabled' do
      before do
        allow(Itil::ItTask).to receive(:search_migration_enabled?).and_return(true)
      end

      it 'includes itil_tasks in dependent_models array' do
        dependent_models = [:notes, :requested_catalog_items]
        dependent_models << :itil_tasks if Itil::ItTask.search_migration_enabled?
        expect(dependent_models).to include(:itil_tasks)
      end

      it 'processes notes and itil_tasks' do
        archived_db_ticket.push_archived_dependencies
      end
    end
  end

  describe '#update_alerts' do
    before do
      allow(archived_ticket).to receive(:destroyed?).and_return(true)
      allow(archived_ticket).to receive(:source).and_return(TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
      allow(account).to receive(:itom_dis_alert_inc?).and_return(false)
    end

    context 'when Ams account config is blank' do
      before do
        allow(::Ams).to receive(:account_config).and_return(nil)
      end

      it 'returns nil' do
        expect(Ams::UpdateTicketAlertsWorker).not_to receive(:enqueue)
        archived_ticket.send(:update_alerts)
      end
    end

    context 'when Ams account config is present' do
      before do
        save_alert_config if Ams.account_config.blank?
      end

      context 'when not destroyed' do
        before do
          allow(archived_ticket).to receive(:destroyed?).and_return(false)
        end

        it 'does not unlink alerts' do
          expect(Ams::UpdateTicketAlertsWorker).not_to receive(:enqueue)
          archived_ticket.send(:update_alerts)
        end
      end

      context 'when destroyed' do
        before do
          allow(archived_ticket).to receive(:destroyed?).and_return(true)
        end

        context 'when unlink_alerts? is true' do
          context 'when itom_dis_alert_inc? is true' do
            before do
              allow(account).to receive(:itom_dis_alert_inc?).and_return(true)
            end

            it 'calls unlink_alerts' do
              expect(archived_ticket).to receive(:unlink_alerts)
              archived_ticket.send(:update_alerts)
            end
          end

          context 'when source is alerts' do
            before do
              allow(archived_ticket).to receive(:source).and_return(TicketConstants::SOURCE_KEYS_BY_TOKEN[:alerts])
            end

            it 'calls unlink_alerts' do
              expect(Ams::UpdateTicketAlertsWorker).to receive(:enqueue)
              archived_ticket.send(:update_alerts)
            end
          end
        end

        context 'when unlink_alerts? is false' do
          before do
            allow(account).to receive(:itom_dis_alert_inc?).and_return(false)
            allow(archived_ticket).to receive(:source).and_return(TicketConstants::SOURCE_KEYS_BY_TOKEN[:email])
          end

          it 'does not call unlink_alerts' do
            expect(Ams::UpdateTicketAlertsWorker).not_to receive(:enqueue)
            archived_ticket.send(:update_alerts)
          end
        end
      end
    end
  end
end
