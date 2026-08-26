# frozen_string_literal: true

require_relative '../../../spec_helper'
require_relative '../../../helpers/status_page/migrations/payloads_helper'

RSpec.describe StatusPage::Migrations::AgentsImportService, type: :serviceobject do
  include StatusPage::Migrations::PayloadsHelper
  include WorkspaceHelper
  include UsersHelper

  let(:agents_import_json) { agents_json }
  let(:fst_account_id) { Faker::Number.number(digits: 8).to_i }
  let(:redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_SYNC, account_id: account.id) }
  let(:id_mappings_redis_key) { format(Redis::RedisKeys::FRESHSTATUS_MIGRATION_AGENTS_ID_MAP, account_id: account.id) }
  let(:import_status) { BaseRedis.get_full_hash(redis_key) }
  subject { described_class.new(fst_account_id: fst_account_id, import_status: import_status) }

  describe '#call' do
    before do
      allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents_mapping, default_value: {}).and_return({})
    end

    context 'with valid data' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents, default_value: {}).and_return(agents_import_json)
      end

      context 'when import is successful' do
        it 'maps id and write to S3' do
          write_service_instance = instance_double(StatusPage::Migrations::DataHandlers::WriteService)
          allow(StatusPage::Migrations::DataHandlers::WriteService).to receive(:new).and_return(write_service_instance)
          allow(write_service_instance).to receive(:call)

          subject.call
          user_emails = agents_import_json['agents'].map { |json| json['user_details']['email'] }
          users_from_db = User.where(email: user_emails)
          mapping = agents_import_json['agents'].each_with_object({}) do |json, hash|
            user = users_from_db.find_by(email: json['user_details']['email'])
            hash[json['user_details']['id'].to_s] = user.id.to_s if user
          end
          expect(BaseRedis.key_exists?(id_mappings_redis_key)).to be_falsey
          expect(write_service_instance).to have_received(:call).with(module_name: :agents_mapping, data: mapping)
        end
      end

      context 'when agent creation fails' do
        before do
          allow(StatusPage::Migrations::AgentCreator).to receive(:call).and_raise(StatusPage::Exceptions::ImportException.new('Error'))
        end

        it 'raises an exception' do
          expect { subject.call }.to raise_error(StatusPage::Exceptions::ImportException, 'Error')
        end
      end

      context 'when sidekiq shutdown occurs' do
        before do
          allow(StatusPage::Migrations::AgentCreator).to receive(:call).and_raise(Sidekiq::Shutdown.new)
        end

        it 'logs and raises an exception' do
          allow(Rails.logger).to receive(:info)
          expect { subject.call }.to raise_error(Sidekiq::Shutdown)
          expect(Rails.logger).to have_received(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Started for FST account ID: #{fst_account_id}")
          expect(Rails.logger).to have_received(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Sidekiq is shutting down")
        end
      end

      context 'when import is already done' do
        before do
          BaseRedis.add_to_hash(redis_key, 'agents', true)
        end

        it 'does not import agents' do
          expect { subject.call }.not_to change { Agent.count }
        end

        it 'logs info' do
          expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Started for FST account ID: #{fst_account_id}")
          expect(Rails.logger).to receive(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Already imported for FST account ID: #{fst_account_id}")
          subject.call
        end
      end
    end

    context 'when email is not present' do
      before do
        agents_import_json['agents'] = agents_import_json['agents'][0..0]
        agents_import_json['agents'].first['user_details']['email'] = nil
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents, default_value: {}).and_return(agents_import_json)
      end

      it 'does not import agents' do
        expect { subject.call }.not_to change { Agent.count }
      end
    end

    context 'when import fails in between' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents, default_value: {}).and_return(agents_import_json)
        allow(StatusPage::Migrations::AgentCreator).to receive(:call).and_wrap_original do |method, **kwargs|
          raise StatusPage::Exceptions::ImportException.new('Error') if kwargs[:email] == agents_import_json['agents'][1]['user_details']['email']
          method.call(**kwargs)
        end
      end

      it 'sets mapping and index in redis' do
        expect { subject.call }.to raise_error(StatusPage::Exceptions::ImportException, 'Error')
        imported_index = BaseRedis.get_full_hash(redis_key)['agents_index'].to_i
        imported_agent = User.find_by(email: agents_import_json['agents'][0]['user_details']['email'])
        id_mapping = BaseRedis.get_full_hash(id_mappings_redis_key)
        expect(imported_index).to eq(1)
        expect(id_mapping).to eq(agents_import_json['agents'][0]['user_details']['id'].to_s => imported_agent.id.to_s)
      end
    end

    context 'when agent is already imported' do
      let(:agent_id) { agents_import_json['agents'].first['user_details']['id'] }
      let(:agent) { add_agent(account, { email: agents_import_json['agents'].first['user_details']['email'] }) }
      before do
        agents_import_json['agents'] = agents_import_json['agents'][0..0]
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents, default_value: {}).and_return(agents_import_json)

      end

      context 'when mapping is present in s3' do
        before do
          allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents_mapping, default_value: {}).and_return(agent_id.to_s => agent.id)
        end

        it 'does not import agents' do
          expect { subject.call }.not_to change { Agent.count }
        end

        it 'logs info' do
          allow(Rails.logger).to receive(:info)
          subject.call
          expect(Rails.logger).to have_received(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Started for FST account ID: #{fst_account_id}")
          expect(Rails.logger).to have_received(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Total agents to import: #{agents_import_json['agents'].size}")
          expect(Rails.logger).to have_received(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Agent with ID: #{agents_import_json['agents'].first['user_details']['id']} already imported")
          expect(Rails.logger).to have_received(:info).with("#{StatusPage::Migrations::Constants::LOG_INFO} #{described_class.name} - Completed for FST account ID: #{fst_account_id}")
        end
      end

      context 'when mapping is present in redis' do
        before do
          BaseRedis.add_to_hash(id_mappings_redis_key, agent_id, agent.id)
        end

        it 'does not import agents' do
          expect { subject.call }.not_to change { Agent.count }
        end
      end
    end

    context 'when agent already exists' do
      before do
        agents_import_json['agents'] = agents_import_json['agents'][0..0]
        agent_email = agents_import_json['agents'].first['user_details']['email']
        add_agent(account, { email: agent_email })
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents, default_value: {}).and_return(agents_import_json)
      end

      it 'does not import agents' do
        expect { subject.call }.not_to change { Agent.count }
      end

      it 'maps id and write to S3' do
        write_service_instance = instance_double(StatusPage::Migrations::DataHandlers::WriteService)
        allow(StatusPage::Migrations::DataHandlers::WriteService).to receive(:new).and_return(write_service_instance)
        allow(write_service_instance).to receive(:call)

        subject.call
        user_emails = agents_import_json['agents'].map { |json| json['user_details']['email'] }
        users_from_db = User.where(email: user_emails)
        mapping = agents_import_json['agents'].each_with_object({}) do |json, hash|
          user = users_from_db.find_by(email: json['user_details']['email'])
          hash[json['user_details']['id'].to_s] = user.id.to_s if user
        end
        expect(write_service_instance).to have_received(:call).with(module_name: :agents_mapping, data: mapping)
      end
    end

    context 'when email is present as a requester' do
      before do
        agents_import_json['agents'] = agents_import_json['agents'][0..0]
        agent_email = agents_import_json['agents'].first['user_details']['email']
        add_new_user(account, { email: agent_email })
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents, default_value: {}).and_return(agents_import_json)
      end

      it 'does not import agents' do
        expect { subject.call }.not_to change { Agent.count }
      end

      it 'maps id and write to S3' do
        write_service_instance = instance_double(StatusPage::Migrations::DataHandlers::WriteService)
        allow(StatusPage::Migrations::DataHandlers::WriteService).to receive(:new).and_return(write_service_instance)
        allow(write_service_instance).to receive(:call)

        subject.call
        user_emails = agents_import_json['agents'].map { |json| json['user_details']['email'] }
        users_from_db = User.where(email: user_emails)
        mapping = agents_import_json['agents'].each_with_object({}) do |json, hash|
          user = users_from_db.find_by(email: json['user_details']['email'])
          hash[json['user_details']['id'].to_s] = user.id.to_s if user
        end
        expect(write_service_instance).to have_received(:call).with(module_name: :agents_mapping, data: mapping)
      end
    end

    context 'when data is not present' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents, default_value: {}).and_return({})
      end

      it 'does not import agents' do
        expect { subject.call }.not_to change { Agent.count }
      end
    end

    context 'when agents are empty' do
      before do
        allow_any_instance_of(StatusPage::Migrations::DataHandlers::ReadService).to receive(:call).with(module_name: :agents, default_value: {}).and_return({ 'agents' => [] })
      end

      it 'does not import agents' do
        expect { subject.call }.not_to change { Agent.count }
      end
    end
  end
end
