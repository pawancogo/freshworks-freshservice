# frozen_string_literal: true
require_relative('../../spec_helper')

RSpec.describe InstanceManagement::DataValidatorController, type: :controller, instance_management: true do
  routes { InstanceManagement::Engine.routes }
  before { setup }
  let(:current_account) { Account.current }
  let(:source_account) { @source_account }
  let(:sandbox_account) { Account.current }
  let(:current_instance) { FactoryBot.create(:cloned_instance, { source_account_id: source_account.id, parent_account_id: source_account.id, cloned_account_id: sandbox_account.id }) }
  let(:redis_key) { Redis::RedisKeys::IM_DATA_VALIDATOR % { account_id: "#{source_account.id}_#{sandbox_account.id}"} }
  let(:config_set) { FactoryBot.create(:config_set, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, target_instance_id: current_instance.id, operation_context: InstanceManagement::ConfigSet.operation_contexts[:clone_account], source_account_id: source_account.id }) }

  before do
    current_instance.status = InstanceManagement::ClonedInstance.statuses[:completed]
    current_instance.save(validate: false)

    allow_any_instance_of(Account).to receive(:im_sandbox?).and_return(true)
    allow_any_instance_of(Account).to receive(:current_instance).and_return(current_instance)
  end

  describe 'GET #data_diff' do
    context 'when diff status is blank' do
      it 'enqueues a Sidekiq worker and updates diff status' do
        BaseRedis.remove_key(redis_key)
        expect(SidekiqWorker).to receive(:enqueue).with(::InstanceManagement::DataValidator, { account_id: source_account.id, sandbox_account_id: sandbox_account.id, acts_as_tenant: true, action: :alert })
        get :data_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq('calculation_in_progress')
      end
    end

    context 'when diff status is not blank' do
      it 'When data diff is in progress return the existing diff status' do
        BaseRedis.set_key(redis_key, 'calculation_in_progress')
        get :data_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq('calculation_in_progress')
      end

      it 'When data diff computation is done and diff is present' do
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:additional_data).and_return({ 'data_diff_error' => true })
        allow_any_instance_of(InstanceManagement::ConfigSet).to receive(:target_cloned_instance).and_return(current_instance)

        data_diff = {'test_key' => 'test_value'}
        file_path = "#{config_set.path}/data_diff_error.json"
        CloudAdapter::Storage.store(file_path, data_diff.to_json, S3_CONFIG[:bucket])

        get :data_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq(data_diff)
      end

      it 'When api diff computation is done and diff is present' do
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:additional_data).and_return({ 'data_comparator_status' => true })
        allow_any_instance_of(InstanceManagement::ConfigSet).to receive(:target_cloned_instance).and_return(current_instance)

        data_diff = {'test_key' => 'test_value'}
        file_path = "#{config_set.path}/api_name_compare.json"
        CloudAdapter::Storage.store(file_path, data_diff.to_json, S3_CONFIG[:bucket])

        get :api_name_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq(data_diff)
      end

      it 'When configuration diff computation is done and diff is present' do
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:additional_data).and_return({ 'data_comparator_status' => true })
        allow_any_instance_of(InstanceManagement::ConfigSet).to receive(:target_cloned_instance).and_return(current_instance)

        data_diff = {'test_key' => 'test_value'}
        file_path = "#{config_set.path}/ins_cong_compare.json"
        CloudAdapter::Storage.store(file_path, data_diff.to_json, S3_CONFIG[:bucket])

        get :configuration_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq(data_diff)
      end

      it 'When data diff computation is done and diff is blank' do
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:additional_data).and_return({ 'data_diff_error' => false })

        get :data_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq('data_copied_are_identical')
      end

      it 'When api diff computation done but failed' do
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:additional_data).and_return({ 'data_comparator_status' => false })

        get :api_name_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq('diff_not_generated')
      end

      it 'When configuration diff computation is not done' do
        get :configuration_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq('diff_not_generated')
      end
    end

    context 'when tried from wrong account' do
      it 'when account is not sandbox' do
        allow_any_instance_of(Account).to receive(:im_sandbox?).and_return(false)
        get :data_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq('operation_supported_from_sandbox_account_only')
      end

      it 'When sandbox account creation is not successful' do
        allow_any_instance_of(InstanceManagement::ClonedInstance).to receive(:completed?).and_return(false)

        get :data_diff, format: 'json'
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['response_data']).to eq('account_not_created_successfully')
      end
    end
  end
end
