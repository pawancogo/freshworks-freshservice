# frozen_string_literal: true
require_relative '../spec_helper'

describe Software::SaasAppProcessor do
  include Cmdb::CmdbTestHelper
  include Cmdb::RedisClearHelper
  include Software::ApplicationsTestHelper

  before do
  end

  it 'should create saas app' do
    Sidekiq::Testing.inline! do
      args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_name = Faker::Name.name
      app_payload = { name: app_name, label: app_name, application_type: 'saas', source: 'zoom', config_id: "#{args[:config_id]}", instance_identifier: "#{args[:instance_identifier]}" }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      app = Account.current.cmdb_applications.find_by_name(app_name)
      expect(app.name).to be_eql(app_name)
    end
  end

  it 'should not update saas app if no matching criteria' do
    Sidekiq::Testing.inline! do
      args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_name = Faker::Name.name
      app_payload = { name: app_name, label: app_name, application_type: 'saas', source: 'zoom', config_id: "#{args[:config_id]}", instance_identifier: "#{args[:instance_identifier]}" }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      app = Account.current.cmdb_applications.find_by_name(app_name)
      updated_app_label = Faker::Name.name
      updated_app_payload = { name: updated_app_label, label: app_name, application_type: 'saas', source: 'onelogin', config_id: SecureRandom.uuid, instance_identifier: args[:instance_identifier] }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(updated_app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      expect(app.reload.name).not_to be_eql(updated_app_label)
    end
  end

  it 'should update saas app by config_id and instance_identifier' do
    Sidekiq::Testing.inline! do
      args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_name = Faker::Name.name
      app_payload = { name: app_name, label: app_name, application_type: 'saas', source: 'zoom', config_id: "#{args[:config_id]}", instance_identifier: "#{args[:instance_identifier]}" }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      app = Account.current.cmdb_applications.find_by_name(app_name)
      updated_app_label = Faker::Name.name
      updated_app_payload = { name: updated_app_label, label: updated_app_label, application_type: 'saas', source: 'zoom', config_id: "#{args[:config_id]}", instance_identifier: "#{args[:instance_identifier]}" }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(updated_app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      expect(app.reload.name).to be_eql(updated_app_label)
    end
  end

  it 'should not update saas app by source with config_id or label' do
    Sidekiq::Testing.inline! do
      args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_name = Faker::Name.name
      app_payload = { name: app_name, label: app_name, application_type: 'saas', source: 'zoom', config_id: "#{args[:config_id]}" }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      app = Account.current.cmdb_applications.find_by_name(app_name)
      updated_app_label = Faker::Name.name
      updated_app_payload = { name: updated_app_label, label: app_name, application_type: 'saas', source: 'zoom', config_id: "#{args[:config_id]}" }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(updated_app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      expect(app.reload.name).not_to be_eql(updated_app_label)
    end
  end

  it 'should update saas app by only name and source' do
    Sidekiq::Testing.inline! do
      args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app = create_application
      source = create_app_source('zoom')
      app.sources = [source]
      config_id = SecureRandom.uuid
      updated_app_payload = { name: app.name, label: app.name, application_type: 'saas', source: 'zoom', config_id: config_id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(updated_app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      expect(app.reload.config_id).to be_eql(config_id)
    end
  end

  it 'should update saas app by only name' do
    Sidekiq::Testing.inline! do
      args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app = create_application
      config_id = SecureRandom.uuid
      updated_app_payload = { name: app.name, label: app.name, application_type: 'saas', source: 'zoom', config_id: config_id }
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(updated_app_payload))
      Software::SaasAppDataProcessor.new.perform(args)
      expect(app.reload.config_id).to be_eql(config_id)
    end
  end

  it 'should create saas app with graph data' do
    Sidekiq::Testing.inline! do
      args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_name = 'zoom'
      app_payload = { name: app_name, label: app_name, application_type: 'saas', source: 'zoom', config_id: "#{args[:config_id]}", instance_identifier: "#{args[:instance_identifier]}" }
      additional_data = {
        last_sync_date: DateTime.now.utc.iso8601(6),
        graph_data: [
            {
                name: 'User License',
                type: 'line',
                metric: 'Licenses Consumed',
                data: [100, rand(99)]
            },
            {
                name: 'Permission Set Licenses',
                type: 'line',
                metric: 'Licenses Consumed',
                data: [100, rand(99)]
            }
        ]
      }
      app_payload[:additional_data] = additional_data.deep_dup
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_payload.deep_dup))
      Software::SaasAppDataProcessor.new.perform(args.deep_dup)
      app = Account.current.cmdb_applications.find_by_name(app_name)
      expect(app.name).to be_eql(app_name)
    end
  end

  # salesforce app
  it 'should create saas app with nested graph data' do
    Sidekiq::Testing.inline! do
      args = { correlation_id: SecureRandom.uuid, instance_identifier: SecureRandom.uuid, payload_type: 'application', config_id: SecureRandom.uuid, transaction_id: SecureRandom.uuid, payload_id: SecureRandom.uuid, trace_id: SecureRandom.uuid }
      app_name = 'salesforce'
      app_payload = { name: app_name, label: app_name, application_type: 'saas', source: 'salesforce', config_id: "#{args[:config_id]}", instance_identifier: "#{args[:instance_identifier]}" }
      additional_data = {
        last_sync_date: DateTime.now.utc.iso8601(6),
        graph_data: [
            {
                name: 'User License',
                type: 'line',
                metric: 'Licenses Consumed',
                data: [
                    {
                        name: 'Sub User License 1',
                        data: [100, rand(99)]
                    },
                    {
                        name: 'Sub User License 2',
                        data: [100, rand(99)]
                    }
                ]
            },
            {
                name: 'Permission Set Licenses',
                type: 'line',
                metric: 'Licenses Consumed',
                data: [
                    {
                        name: 'Sub Permission Set Licenses 1',
                        data: [100, rand(99)]
                    },
                    {
                        name: 'Sub Permission Set Licenses 2',
                        data: [100, rand(99)]
                    }
                ]
            }
        ]
      }
      app_payload[:additional_data] = additional_data.deep_dup
      allow_any_instance_of(Software::SaasDiscovery::Properties).to(receive(:fetch_payload).and_return(app_payload.deep_dup))
      Software::SaasAppDataProcessor.new.perform(args.deep_dup)
      app = Account.current.cmdb_applications.find_by_name(app_name)
      expect(app.name).to be_eql(app_name)
    end
  end
end
