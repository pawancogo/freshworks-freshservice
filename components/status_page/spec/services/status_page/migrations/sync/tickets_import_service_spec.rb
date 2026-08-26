# frozen_string_literal: true

require_relative '../../../../spec_helper'
require_relative '../../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::Sync::TicketsImportService, type: :serviceobject do
  include TicketHelper
  include StatusPage::Migrations::PayloadsHelper

  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  let(:tickets) do
    3.times.map { create_ticket }
  end
  let(:ticket_sp_incident_mapping) do
    tickets.each_with_object({}) do |ticket, mapping|
      mapping[ticket.id.to_s] = Faker::Number.number(digits: 3).to_i
    end
  end
  let(:status_page_configs_import_json) { status_page_configs_json }

  describe '#call' do
    context 'when ticket_sp_incident_mapping is present' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :ticket_sp_incident_mapping, default_value: {}).and_return(ticket_sp_incident_mapping)
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :status_page_configs, default_value: {}).and_return(status_page_configs_import_json)
      end

      it 'updates status page reference id' do
        described_class.call(fst_account_id: fst_account_id)
        ticket_sp_incident_mapping.each do |ticket_id, ref_id|
          expect(Workspace.current.schema_less_tickets.find_by(ticket_id: ticket_id.to_i).status_page_ref_id).to eq(ref_id)
        end
      end

      context 'when update fails' do
        before do
          allow_any_instance_of(Helpdesk::SchemaLessTicket).to receive(:update!).and_raise(ActiveRecord::RecordInvalid)
        end

        it 'raises an exception' do
          expect { described_class.call(fst_account_id: fst_account_id) }.to raise_error(ActiveRecord::RecordInvalid)
        end
      end

      it 'creates module mappings for tickets' do
        expect { described_class.call(fst_account_id: fst_account_id) }
          .to change { StatusPage::ModuleMapping.count }.by(tickets.size)
      end

      it 'creates module mappings with correct data' do
        described_class.call(fst_account_id: fst_account_id)

        tickets.each do |ticket|
          mapping = ticket.status_page_module_mappings.first
          expect(mapping).to be_present
          expect(mapping.status_page_id).to eq(status_page_configs_import_json['id'])
          expect(mapping.disruption_id).to eq(ticket_sp_incident_mapping[ticket.id.to_s])
          expect(mapping.module_type).to eq('Helpdesk::Ticket')
        end
      end

      it 'also updates status_page_ref_id for backward compatibility' do
        described_class.call(fst_account_id: fst_account_id)

        ticket_sp_incident_mapping.each do |ticket_id, ref_id|
          expect(Workspace.current.schema_less_tickets.find_by(ticket_id: ticket_id.to_i).status_page_ref_id).to eq(ref_id)
        end
      end

      context 'when status_page_configs is missing from S3' do
        before do
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :status_page_configs, default_value: {}).and_return({})
        end

        it 'raises an exception' do
          expect { described_class.call(fst_account_id: fst_account_id) }
            .to raise_error(StatusPage::Exceptions::ImportException, "#{described_class.name} - Status page config not found in S3")
        end
      end
    end

    context 'when ticket_sp_incident_mapping is not present' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :ticket_sp_incident_mapping, default_value: {}).and_return({})
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :status_page_configs, default_value: {}).and_return(status_page_configs_import_json)
      end

      it 'does not update status page reference id' do
        described_class.call(fst_account_id: fst_account_id)
        tickets.each do |ticket|
          expect(ticket.reload.status_page_ref_id).to be_nil
        end
      end

      it 'logs info' do
        expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Started for FST account ID: #{fst_account_id}")
        expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Total count of status page ref id to be updated: 0")
        expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - No ticket status page ref id found to sync")
        expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Completed for FST account ID: #{fst_account_id}")
        described_class.call(fst_account_id: fst_account_id)
      end
    end
  end
end
