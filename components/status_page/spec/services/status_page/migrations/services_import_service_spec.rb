# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::ServicesImportService, type: :serviceobject do
  include Cmdb::CmdbTestHelper
  include StatusPage::Migrations::PayloadsHelper
  include WorkspaceHelper

  let(:services_export_json) { services_json }
  let(:fst_account_id) { Faker::Number.number(digits: 1).to_i }
  let(:services_json_path) { format('%{fst_account_id}/components.json', fst_account_id: fst_account_id) }
  let(:redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SYNC, account_id: @account.id) }
  let(:id_mappings_redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SERVICES_ID_MAP, account_id: @account.id) }
  let(:import_status) { BaseRedis.get_full_hash(redis_key) }

  before do
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :services, default_value: {}).and_return(services_export_json)
    allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :service_mapping, default_value: {}).and_return({})
  end

  it 'creates service' do
    service_name = services_export_json['service_details'][0]['name']
    described_class.call(fst_account_id: fst_account_id, import_status: import_status)
    expect(Cmdb::ConfigItem.find_by(ci_type: Cmdb::CiType.services, name: service_name)).to be_present
  end

  context 'on successful import' do
    before do
      services_export_json['service_details'] = services_export_json['service_details'][0..2]
    end

    it 'maps id and write to S3' do
      write_service_instance = instance_double(StatusPage::Migrations::DataHandlers::WriteService)
      allow(StatusPage::Migrations::DataHandlers::WriteService).to receive(:new).and_return(write_service_instance)
      allow(write_service_instance).to receive(:call)

      described_class.call(fst_account_id: fst_account_id, import_status: import_status)
      service_names = services_export_json['service_details'].map { |json| json['name'] }
      services_from_db = Cmdb::ConfigItem.where(ci_type: Cmdb::CiType.services, name: service_names)
      mapping = services_export_json['service_details'].each_with_object({}) do |json, hash|
        service = services_from_db.find_by(name: json['name'])
        hash[json['id'].to_s] = { service_id: service.id, external_display_id: service.display_id }.to_json if service
      end
      expect(BaseRedis.key_exists?(id_mappings_redis_key)).to be_falsey
      expect(write_service_instance).to have_received(:call).with(module_name: :service_mapping, data: mapping)
    end
  end

  context 'when redis key is set' do
    before { BaseRedis.add_to_hash(redis_key, 'services_index', 3) }

    it 'creates service from the next index set in redis' do
      first_service_name = services_export_json['service_details'][2]['name']
      second_service_name = services_export_json['service_details'][3]['name']
      described_class.call(fst_account_id: fst_account_id, import_status: import_status)
      expect(Cmdb::ConfigItem.find_by(ci_type: Cmdb::CiType.services, name: second_service_name)).to be_present
      expect(Cmdb::ConfigItem.find_by(ci_type: Cmdb::CiType.services, name: first_service_name)).to be_nil
    end
  end

  context 'when service is already imported' do
    let(:service_id) { Faker::Number.number(digits: 8).to_i }

    before do
      services_export_json['service_details'] = services_export_json['service_details'][0..0]
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :services, default_value: {}).and_return(services_export_json)
    end

    context 'when mapping is present in s3' do
      before do
        fst_service_id = services_export_json['service_details'][0]['id']
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :service_mapping, default_value: {}).and_return(fst_service_id.to_s => { service_id: service_id, external_display_id: service_id })
      end

      it 'does not create service' do
        expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Cmdb::ConfigItem.where(ci_type: Cmdb::CiType.services).count }
      end
    end

    context 'when mapping is present in redis' do
      before do
        fst_service_id = services_export_json['service_details'][0]['id']
        BaseRedis.add_to_hash(id_mappings_redis_key, fst_service_id, { service_id: service_id, external_display_id: service_id }.to_json)
      end

      it 'does not create service' do
        expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Cmdb::ConfigItem.where(ci_type: Cmdb::CiType.services).count }
      end
    end
  end

  context 'when services data is not found' do
    before { allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :services, default_value: {}).and_return({}) }

    it 'does not import services' do
      expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.not_to change { Cmdb::ConfigItem.where(ci_type: Cmdb::CiType.services).count }
    end
  end

  context 'when service asset type is disabled' do
    before { @account.ci_types.services.update(disabled: true) }
    after { @account.ci_types.services.update(disabled: false) }

    it 'raises error' do
      expect { described_class.call(fst_account_id: fst_account_id, import_status: import_status) }.to raise_error(StatusPage::Exceptions::ImportException, include('Services asset type disabled'))
    end
  end

  context 'when any other error occurs' do
    let(:services_export_json) do
      services_json.tap do |hsh|
        hsh['service_details'][1]['name'] = nil
      end
    end

    it 'sets the redis key' do
      expect do
        expect(BaseRedis).to receive(:add_to_hash).with(id_mappings_redis_key, anything, anything)
        expect(BaseRedis).to receive(:incr_value_of_hash_key).with(redis_key, 'services_index')
        described_class.call(fst_account_id: fst_account_id, import_status: import_status)
      end.to raise_error(NoMethodError)
    end
  end

  context 'when unique name validation is enabled' do
    let(:service) { create_config_item(ci_type: Cmdb::CiType.services) }

    before do
      set_field_as_mandatory(name: 'name', is_unique: true)
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :services, default_value: {}).and_return({'service_details' => [{ 'id' => 1, 'name' => "#{service.name}"}]})
    end

    it 'creates service' do
      described_class.call(fst_account_id: fst_account_id, import_status: import_status)
      expect(Cmdb::ConfigItem.where(name: service.name).count).to eq(2)
    end
  end

  context 'when current workspace is different than primary workspace' do
    let(:new_it_ws) { create_workspaces({ template_type: Workspace::TEMPLATE_TYPE[:it] }) }

    before do
      new_it_ws.make_current
    end

    it 'creates services in the current workspace' do
      described_class.call(fst_account_id: fst_account_id, import_status: import_status)
      expect(Cmdb::ConfigItem.where(workspace_id: new_it_ws.display_id).count).to eq(services_export_json['service_details'].size)
    end
  end
end
