# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/migrations/payloads_helper'
require Rails.root.join('components/change/spec/helpers/change/change_window_test_helper.rb')

RSpec.describe StatusPage::Migrations::MaintenanceImportService, type: :serviceobject do
  include StatusPage::Migrations::PayloadsHelper
  include Cmdb::CmdbTestHelper
  include Change::ChangeWindowsTestHelper

  let(:fst_account_id) { Faker::Number.number(digits: 1).to_i }
  let(:maintenances_export_json) { maintenances_json }
  let(:maintenance_updates_export_json) { maintenance_updates_json }
  let(:agents_mapping_export_json) { { '529' => @agent.id } }
  let(:services_mapping_export_json) do
    service = create_config_item(ci_type_id: Cmdb::CiType.services.id )
    {
      '1643' => {
        'service_id' => service.id,
        'external_display_id' => service.display_id
      }.to_json
    }
  end
  let(:redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SYNC, account_id: @account.id) }
  let(:id_mappings_redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_MAINTENANCES_ID_MAP, account_id: @account.id) }
  let(:change_id_mappings_redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_CHANGES_ID_MAP, account_id: @account.id) }
  let(:import_status) { BaseRedis.get_full_hash(redis_key) }
  subject { described_class.new(fst_account_id: fst_account_id, import_status: import_status) }

  before do
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents_mapping).and_return(agents_mapping_export_json)
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenances, default_value: {}).and_return(maintenances_export_json)
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenance_updates, default_value: {}).and_return(maintenance_updates_export_json)
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenances_mapping, default_value: {}).and_return({})
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :changes_mapping, default_value: {}).and_return({})
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :service_mapping, default_value: {}).and_return(services_mapping_export_json)
  end

  it 'imports the maintenance data' do
    expect { subject.call }.to change { Itil::ChangeWindow.count }.by(maintenances_export_json['maintenances'].size)
  end

  it 'imports maintenance updates data' do
    expect { subject.call }.to change { Itil::Note.count }.by(maintenance_updates_export_json['maintenance_updates'][0].size)
  end

  it 'does not import public maintenance updates' do
    expect { subject.call }.to change { Itil::Note.count }.by(maintenance_updates_export_json['maintenance_updates'][0]['updates'].size - 2)
  end

  it 'imports the change data' do
    expect { subject.call }.to change { Itil::Change.count }.by(maintenances_export_json['maintenances'].size)
  end

  it 'associates the services to the change' do
    subject.call
    expect(Itil::Change.find_by(subject: "[IMPORTED]: #{maintenances_export_json['maintenances'][0]['title']}").impacted_service_ids).to be_present
  end

  context 'when maintenance data is not available' do
    before do
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenances, default_value: {}).and_return({})
    end

    it 'does not import the maintenance data' do
      expect { subject.call }.not_to change { Itil::ChangeWindow.count }
    end
  end

  context 'when maintenance updates data is not available' do
    before do
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenance_updates, default_value: {}).and_return({})
    end

    it 'imports maintenances' do
      expect { subject.call }.to change { Itil::ChangeWindow.count }.by(maintenances_export_json['maintenances'].size)
    end
  end

  context 'when agent mapping data is not available' do
    before do
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents_mapping).and_return(nil)
    end

    it 'does not import the maintenance data' do
      expect { subject.call }.to raise_error(NoMethodError)
    end
  end

  context 'when maintenance data title contains special characters' do
    let(:maintenance_title) { Faker::Name.name }
    before do
      maintenances_export_json['maintenances'][0]['title'] = maintenance_title + ' 🌍'
    end

    it 'maintenance window should be created and special characters should be removed' do
      subject.call
      maintenance_window = Itil::ChangeWindow.find_by(name: "[IMPORTED]: #{maintenance_title}")
      expect(maintenance_window).to be_present
    end
  end

  context 'when maintenance is created' do
    context 'when end_time is in the future' do
      before do
        # Faker::Lorem collisions with other maintenances (or leftover rows) make find_by(subject:) flaky.
        maintenances_export_json['maintenances'].last['title'] = 'maintenance_import_future_end_unique'
      end

      it 'creates the change in open state' do
        subject.call
        expect(Itil::Change.find_by(subject: '[IMPORTED]: maintenance_import_future_end_unique').status).to eq(1)
      end
    end

    context 'when end_time is in the past' do
      before do
        maintenances_export_json['maintenances'][0]['title'] = 'maintenance_import_past_end_unique'
      end

      it 'creates the change in closed state' do
        subject.call
        expect(Itil::Change.find_by(subject: '[IMPORTED]: maintenance_import_past_end_unique').status).to eq(6)
      end
    end

    context 'when change creation fails' do
      let(:change_window) { create_change_window }
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenances_mapping, default_value: {}).and_return({ '3352' => change_window.id })
      end

      context 'when first change creation fails' do
        before do
          allow_any_instance_of(Itil::Change).to receive(:save!).and_raise(ActiveRecord::RecordInvalid)
        end

        it 'does not set the redis key' do
          expect do
            expect(BaseRedis).not_to receive(:add_to_hash).with(redis_key, 'maintenances_index', anything)
            subject.call
          end.to raise_error(ActiveRecord::RecordInvalid)
        end
      end

      context 'when any other change creation fails' do
        let(:maintenances_export_json) do
          maintenances_json.tap do |hsh|
            # Fixed titles: duplicate Faker::Lorem.word across [0]/[1] makes find_by(subject:) match the first Change (flake).
            hsh['maintenances'][0]['title'] = 'maintenance_import_change_fail_first'
            hsh['maintenances'][1]['title'] = 'maintenance_import_change_fail_second'
            hsh['maintenances'][1]['scheduled_start_time'] = nil
          end
        end

        it 'does not re-create the previous changes and sets the redis key' do
          allow(BaseRedis).to receive(:add_to_hash)
          expect { subject.call }.to raise_error(ActiveRecord::NotNullViolation)
          expect(Itil::Change.find_by(subject: "[IMPORTED]: #{maintenances_export_json['maintenances'][1]['title']}")).to be_nil
          change = Itil::Change.find_by(subject: "[IMPORTED]: #{maintenances_export_json['maintenances'][0]['title']}")
          expect(change).to be_present
          expect(BaseRedis).to have_received(:add_to_hash).with(change_id_mappings_redis_key, maintenances_export_json['maintenances'][0]['id'], change.id)
        end
      end
    end

    context 'when redis key is set' do
      # Fixed title so Itil::Change.find_by(subject: ...) cannot match a row from another example (Faker::Lorem collision flake).
      let(:maintenances_export_json) do
        super().tap { |hsh| hsh['maintenances'][0]['title'] = 'restart_test_first_maintenance_skip' }
      end

      before do
        BaseRedis.add_to_hash(redis_key, 'maintenances_index', 1)
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :changes_mapping, default_value: {}).and_return({ '3352' => Faker::Number.number(digits: 1).to_i })
      end

      after do
        BaseRedis.add_to_hash(redis_key, 'maintenances_index', nil)
      end

      context 'when mapping is present in s3' do
        before do
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :changes_mapping, default_value: {}).and_return({ '3352' => Faker::Number.number(digits: 1).to_i })
        end

        it 'restarts from the last successful index' do
          first_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][0]['title']}"
          second_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][1]['title']}"
          subject.call
          expect(Itil::Change.find_by(subject: first_maintenance_title)).to be_nil
          expect(Itil::Change.find_by(subject: second_maintenance_title)).to be_present
        end
      end

      context 'when mapping is present in redis' do
        before do
          BaseRedis.save_full_hash_in_key(change_id_mappings_redis_key, { '3352' => Faker::Number.number(digits: 1).to_i })
        end

        it 'restarts from the last successful index' do
          first_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][0]['title']}"
          second_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][1]['title']}"
          subject.call
          expect(Itil::Change.find_by(subject: first_maintenance_title)).to be_nil
          expect(Itil::Change.find_by(subject: second_maintenance_title)).to be_present
        end
      end
    end

    context 'when changes_id_mapping redis key is set' do
      let(:maintenances_export_json) do
        super().tap { |hsh| hsh['maintenances'][0]['title'] = 'restart_test_first_maintenance_skip' }
      end

      before do
        BaseRedis.add_to_hash(redis_key, 'maintenances_index', 1)
        BaseRedis.add_to_hash(redis_key, 'changes_id_mappings', { '3352' => Faker::Number.number(digits: 1).to_i }.to_json)
      end

      after do
        BaseRedis.add_to_hash(redis_key, 'maintenances_index', nil)
      end

      it 'restarts from the last successful index' do
        first_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][0]['title']}"
        second_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][1]['title']}"
        subject.call
        expect(Itil::Change.find_by(subject: first_maintenance_title)).to be_nil
        expect(Itil::Change.find_by(subject: second_maintenance_title)).to be_present
      end
    end

    context 'when change notes creation fails' do
      before do
        allow_any_instance_of(Itil::Change).to receive_message_chain(:notes, :build).and_raise(ActiveRecord::RecordInvalid)
      end

      it 'does not create the change' do
        expect do
          expect { subject.call }.to raise_error(ActiveRecord::RecordInvalid)
        end.not_to change { Itil::Change.count }
      end

      it 'does not create the change note' do
        expect do
          expect { subject.call }.to raise_error(ActiveRecord::RecordInvalid)
        end.not_to change { Itil::Note.count }
      end
    end
  end

  context 'when maintenance creation fails' do
    context 'when first maintenance creation fails' do
      before do
        allow_any_instance_of(Itil::ChangeWindow).to receive(:save!).and_raise(ActiveRecord::RecordInvalid)
      end

      it 'does not set the redis key' do
        expect do
          expect(BaseRedis).not_to receive(:add_to_hash).with(redis_key, 'maintenances_index', anything)
          subject.call
        end.to raise_error(ActiveRecord::RecordInvalid)
      end
    end

    context 'when any other maintenance creation fails' do
      let(:maintenances_export_json) do
        maintenances_json.tap do |hsh|
          # Fixed titles: duplicate Faker words make find_by(name:) on [1] resolve to [0]'s window (flake).
          hsh['maintenances'][0]['title'] = 'maintenance_import_window_fail_first'
          hsh['maintenances'][1]['title'] = 'maintenance_import_window_fail_second'
          hsh['maintenances'][1]['scheduled_start_time'] = nil
        end
      end

      it 'does sets the redis key with last successful index' do
        allow(BaseRedis).to receive(:add_to_hash)
        expect { subject.call }.to raise_error(ActiveRecord::NotNullViolation)
        expect(Itil::ChangeWindow.find_by(name: "[IMPORTED]: #{maintenances_export_json['maintenances'][1]['title']}")).to be_nil
        maintenance_window = Itil::ChangeWindow.find_by(name: "[IMPORTED]: #{maintenances_export_json['maintenances'][0]['title']}")
        change = maintenance_window.itil_changes.first
        imported_index = BaseRedis.get_full_hash(redis_key)['maintenances_index']
        expect(maintenance_window).to be_present
        expect(BaseRedis).to have_received(:add_to_hash).with(id_mappings_redis_key,  maintenances_export_json['maintenances'][0]['id'], maintenance_window.id)
        expect(BaseRedis).to have_received(:add_to_hash).with(change_id_mappings_redis_key, maintenances_export_json['maintenances'][0]['id'], change.id)
        expect(imported_index).to eq('1')
      end
    end
  end

  context 'when redis key is set' do
    before do
      BaseRedis.add_to_hash(redis_key, 'maintenances_index', 1)
    end

    after do
      BaseRedis.add_to_hash(redis_key, 'maintenances_index', nil)
    end

    context 'when mapping is present in s3' do
      # Fixed title so expectation cannot match a ChangeWindow from another example (avoids Faker collision flake).
      let(:maintenances_export_json) do
        super().tap { |hsh| hsh['maintenances'][0]['title'] = 'restart_test_first_maintenance_skip' }
      end

      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenances_mapping, default_value: {}).and_return({ "3352": Faker::Number.number(digits: 1).to_i })
      end

      it 'restarts from the last successful index' do
        first_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][0]['title']}"
        second_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][1]['title']}"
        subject.call
        expect(Itil::ChangeWindow.find_by(name: first_maintenance_title)).to be_nil
        expect(Itil::ChangeWindow.find_by(name: second_maintenance_title)).to be_present
      end
    end

    context 'when mapping is present in redis' do
      # Fixed title so expectation cannot match a ChangeWindow from another example (avoids Faker collision flake).
      let(:maintenances_export_json) do
        super().tap { |hsh| hsh['maintenances'][0]['title'] = 'restart_test_first_maintenance_skip' }
      end

      before do
        BaseRedis.save_full_hash_in_key(id_mappings_redis_key, { "3352": Faker::Number.number(digits: 1).to_i })
      end

      it 'restarts from the last successful index' do
        first_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][0]['title']}"
        second_maintenance_title = "[IMPORTED]: #{maintenances_export_json['maintenances'][1]['title']}"
        subject.call
        expect(Itil::ChangeWindow.find_by(name: first_maintenance_title)).to be_nil
        expect(Itil::ChangeWindow.find_by(name: second_maintenance_title)).to be_present
      end
    end
  end

  context 'when maintenances are empty' do
    before do
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :maintenances, default_value: {}).and_return({ 'maintenances' => [] })
    end

    it 'does not import maintenances' do
      expect { subject.call }.not_to change { Itil::ChangeWindow.count }
    end
  end
end
