# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::TicketsImportService, type: :serviceobject do
  include StatusPage::Migrations::PayloadsHelper
  include WorkspaceHelper
  include Cmdb::CmdbTestHelper
  include UsersHelper

  let(:fst_account_id) { Faker::Number.number(digits: 8) }
  let(:redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SYNC, account_id: @account.id) }
  let(:id_mappings_redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_TICKETS_ID_MAP, account_id: @account.id) }
  let(:import_status) { BaseRedis.get_full_hash(redis_key) }
  let(:incidents_data) { incidents_json }
  let(:incident_updates) { incident_updates_json }
  let(:valid_updates_count) do
    incident_updates['incident_updates'].sum do |incident|
      incident['updates'].count { |update| update['is_private'] && update['message'].present? }
    end
  end
  let(:service_mapping_json) do
    incidents_data['incidents'].each_with_object({}) do |incident, mapping|
      incident['affected_components'].each do |service|
        config_item = create_config_item({ ci_type_id: Cmdb::CiType.services.id })
        mapping[service['component']] = { 'external_display_id' => config_item.display_id, 'external_id' => config_item.id }.to_json
      end
    end
  end

  before do
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :incidents, default_value: {}).and_return(incidents_data)
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :incident_updates, default_value: {}).and_return({})
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :incident_ticket_mapping, default_value: {}).and_return({})
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :service_mapping, default_value: {}).and_return(service_mapping_json)
    Current::StatusPage.fst_data_migration!
  end

  describe '#call' do
    context 'when incidents data is present' do
      it 'creates tickets' do
        expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to change { Workspace.current.tickets.count }.by(incidents_data['incidents'].count)
      end

      context 'when end_time is not present' do
        before do
          incidents_data['incidents'] = incidents_data['incidents'][0..0]
          incidents_data['incidents'].first['end_time'] = nil
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :incidents, default_value: {}).and_return(incidents_data)
        end

        it 'creates tickets' do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to change { Workspace.current.tickets.where(status: Ticket::TicketField::TicketStatus::OPEN).count }.by(incidents_data['incidents'].count)
        end
      end

      it 'writes incident ticket mapping' do
        write_service_instance = instance_double(StatusPage::Migrations::DataHandlers::WriteService)
        allow(StatusPage::Migrations::DataHandlers::WriteService).to receive(:new).and_return(write_service_instance)
        allow(write_service_instance).to receive(:call)
        described_class.call(fst_account_id: fst_account_id, import_status: import_status)
        created_tickets = Workspace.current.tickets.last(incidents_data['incidents'].count)
        expected_incident_ticket_mapping = incidents_data['incidents'].map do |incident|
          ticket = created_tickets.shift
          [incident['id'].to_s, { id: ticket.id, display_id: ticket.display_id }.to_json]
        end.to_h
        expect(BaseRedis.key_exists?(id_mappings_redis_key)).to be_falsey
        expect(write_service_instance).to have_received(:call).with(module_name: :incident_ticket_mapping, data: expected_incident_ticket_mapping)
      end

      context 'when incident is already imported' do
        let(:ticket_id) { Faker::Number.number(digits: 8).to_i }
        let(:incident_id) { incidents_data['incidents'].first['id'] }

        before do
          incidents_data['incidents'] = incidents_data['incidents'][0..0]
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :incidents, default_value: {}).and_return(incidents_data)

        end

        context 'when mapping is present in s3' do
          before do
            allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :incident_ticket_mapping, default_value: {}).and_return(incident_id.to_s => { id: ticket_id, display_id: ticket_id })
          end

          it 'does not create tickets' do
            expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.tickets.count }
          end
        end

        context 'when mapping is present in redis' do
          before do
            BaseRedis.save_full_hash_in_key(id_mappings_redis_key, { incident_id.to_s => { id: ticket_id, display_id: ticket_id } })
          end

          it 'does not create tickets' do
            expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.tickets.count }
          end
        end
      end

      context 'when an incident fails to create ticket' do
        before do
          allow(Workspace.current.tickets).to receive(:create!).and_wrap_original do |method, *args|
            raise StandardError, 'Error' if args.first[:subject] == "[IMPORTED]: #{incidents_data['incidents'].second['title']}"
            method.call(*args)
          end
        end

        it 'raises import exception' do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to raise_error(StandardError, 'Error')
        end

        it 'sets the index in redis' do
          expect(BaseRedis).to receive(:add_to_hash).with(id_mappings_redis_key, anything, anything)
          expect(BaseRedis).to receive(:incr_value_of_hash_key).with(redis_key, 'tickets_index')
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to raise_error(StandardError, 'Error')
        end

        it 'creates tickets for the incidents that were processed' do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) rescue nil }.to change { Workspace.current.tickets.count }.by(1)
        end
      end
    end

    context 'when incidents data is not present' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :incidents, default_value: {}).and_return({})
      end

      it 'does not create tickets' do
        expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Workspace.current.tickets.count }
      end

      it 'does not write incident ticket mapping' do
        expect_any_instance_of(StatusPage::Migrations::DataHandlers::WriteService).not_to receive(:call)
        described_class.call(fst_account_id: fst_account_id, import_status: import_status)
      end
    end

    context 'when ticket notes creation fails' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :incident_updates, default_value: {}).and_return(incident_updates)
        allow_any_instance_of(Helpdesk::Ticket).to receive_message_chain(:notes, :build).and_raise(ActiveRecord::RecordInvalid)
      end

      it 'does not create the ticket' do
        expect do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to raise_error(ActiveRecord::RecordInvalid)
        end.not_to change { Helpdesk::Ticket.count }
      end

      it 'does not create the ticket note' do
        expect do
          expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to raise_error(ActiveRecord::RecordInvalid)
        end.not_to change { Helpdesk::Note.count }
      end
    end
  end
end
