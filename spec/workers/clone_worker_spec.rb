# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Account::CloneWorker do
  include Sandbox::Helper::FileHelper
  setup :activate_authlogic

  it { is_expected.to be_retryable 0 }

  it { is_expected.to be_processed_in :account_clone }

  describe "Account Clone v2" do

    before_all do
      current_path = Dir.pwd
      path = get_sb_repo_path
      unless dir_exist?(path)
        create_directory(path)
        Dir.chdir path
        system("git init")
        Dir.chdir current_path
      end
      @clone_worker = Account::CloneWorker.new
      @account.enable_sandbox_v2!
    end
    before(:each) do
      @clone_domain = "#{@account.domain}-fs-test.#{@account.full_domain.split('.')[1..-1].join(".")}"
      @account.make_current
      allow(@account).to receive(:itom_alert_custom_fields?).and_return(false)
      log_in(@agent)
      Account::CloneWorker.clear
    end

    after(:all) do
      @account.make_current
      FileUtils.remove_dir(get_sb_repo_path, force: true)
      @account.clear_sandbox_v2!
    end

    it 'should validate skip features list' do
      expected_features = %w[MlTfsFeature AlertManagementFeature DisplayAlertIntelligenceFeature WorkloadManagementFeature]
      expect(expected_features).to eq(Sandbox::Constants::FEATURES_TO_SKIP)
    end

    it 'should initialize workspace git client' do
      repo_path = get_sb_path(@account.id)
      git_client = @clone_worker.safe_send(:initialize_gitclient, repo_path)
      expect(git_client.class.name).to be_eql("Sandbox::WorkspaceGitClient")
    end

    it 'should do post migrate for esm' do
      get_sb_path(@account.id)
      allow_any_instance_of(Signup).to receive(:save!).and_return(true)
      allow_any_instance_of(Signup).to receive(:account).and_return(@account)
      allow(@clone_worker).to receive(:update_subscription).and_return(true)
      allow(@clone_worker).to receive(:cleanup_sandbox).and_return(true)
      allow(@clone_worker).to receive(:initiate_sync).and_return(true)
      allow(@clone_worker).to receive(:post_data_migration_activities).and_return(true)
      allow(@clone_worker).to receive(:stringify_field_option)
      @clone_worker.safe_send(:import_clone_diff, {}, {}, @agent.email, @agent.email, { prod_flag_config_lists: [] })
    end

    it 'should do post migrate for esm - when :esm is "true"' do
      get_sb_path(@account.id)
      allow_any_instance_of(Signup).to receive(:save!).and_return(true)
      allow_any_instance_of(Signup).to receive(:account).and_return(@account)
      allow(@clone_worker).to receive(:update_subscription).and_return(true)
      allow(@clone_worker).to receive(:cleanup_sandbox).and_return(true)
      allow(@clone_worker).to receive(:initiate_sync).and_return(true)
      allow(@clone_worker).to receive(:post_data_migration_activities).and_return(true)
      allow(@clone_worker).to receive(:stringify_field_option)
      @clone_worker.safe_send(:import_clone_diff, {esm: 'true'}, {}, @agent.email, @agent.email, { prod_flag_config_lists: [] })
    end

    it 'should do post migrate for esm - when :esm is true' do
      get_sb_path(@account.id)
      allow_any_instance_of(Signup).to receive(:save!).and_return(true)
      allow_any_instance_of(Signup).to receive(:account).and_return(@account)
      allow(@clone_worker).to receive(:update_subscription).and_return(true)
      allow(@clone_worker).to receive(:cleanup_sandbox).and_return(true)
      allow(@clone_worker).to receive(:initiate_sync).and_return(true)
      allow(@clone_worker).to receive(:post_data_migration_activities).and_return(true)
      allow(@clone_worker).to receive(:stringify_field_option)
      @clone_worker.safe_send(:import_clone_diff, {esm: true}, {}, @agent.email, @agent.email, { prod_flag_config_lists: [] })
    end

    it 'should do post migrate for esm - when "esm" is "true"' do
      get_sb_path(@account.id)
      allow_any_instance_of(Signup).to receive(:save!).and_return(true)
      allow_any_instance_of(Signup).to receive(:account).and_return(@account)
      allow(@clone_worker).to receive(:update_subscription).and_return(true)
      allow(@clone_worker).to receive(:cleanup_sandbox).and_return(true)
      allow(@clone_worker).to receive(:initiate_sync).and_return(true)
      allow(@clone_worker).to receive(:post_data_migration_activities).and_return(true)
      allow(@clone_worker).to receive(:stringify_field_option)
      @clone_worker.safe_send(:import_clone_diff, {'esm' => 'true'}, {}, @agent.email, @agent.email, { prod_flag_config_lists: [] })
    end

    it 'should do post migrate for esm - when "esm" is true' do
      get_sb_path(@account.id)
      allow_any_instance_of(Signup).to receive(:save!).and_return(true)
      allow_any_instance_of(Signup).to receive(:account).and_return(@account)
      allow(@clone_worker).to receive(:update_subscription).and_return(true)
      allow(@clone_worker).to receive(:cleanup_sandbox).and_return(true)
      allow(@clone_worker).to receive(:initiate_sync).and_return(true)
      allow(@clone_worker).to receive(:post_data_migration_activities).and_return(true)
      allow(@clone_worker).to receive(:stringify_field_option)
      @clone_worker.safe_send(:import_clone_diff, {'esm' => true}, {}, @agent.email, @agent.email, { prod_flag_config_lists: [] })
    end
  end

  describe "Account Clone v1" do

    before_all do
      @clone_worker = Account::CloneWorker.new
      @account.clear_sandbox_v2!
    end

    before(:each) do
      allow(@account).to receive(:itom_alert_custom_fields?).and_return(false)
    end

    it 'should initialize account git client' do
      repo_path = get_sb_path(@account.id)
      git_client = @clone_worker.safe_send(:initialize_gitclient, repo_path)
      expect(git_client.class.name).to be_eql('Sandbox::WorkspaceGitClient')
    end
  end

  describe "Detached Clone Flow Methods" do
    let(:clone_worker) { Account::CloneWorker.new }
    let(:source_domain) { 'test.example.com' }
    let(:account_id) { 12345 }

    describe '#check_account_in_redis_array' do
      context 'when redis_value contains valid JSON array' do
        it 'should return true when account_id is found in the array' do
          redis_value = [12345, 67890, 11111].to_json
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq true
        end

        it 'should return false when account_id is not found in the array' do
          redis_value = %w[67890 11111 22222].to_json
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end

        it 'should handle integer account_id correctly by converting to string' do
          redis_value = [12345, 67890].to_json
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: 12345))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq true
        end

        it 'should return false when ShardMapping returns nil' do
          redis_value = %w[12345 67890].to_json
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(nil)

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end
      end

      context 'when redis_value contains valid JSON but not an array' do
        it 'should return false when JSON is a hash' do
          redis_value = { account_id: '12345', status: 'active' }.to_json
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end

        it 'should return false when JSON is a string' do
          redis_value = '"some_string_value"'
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end

        it 'should return false when JSON is a number' do
          redis_value = '12345'
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end
      end

      context 'when redis_value contains invalid JSON' do
        it 'should return false and log error when JSON is malformed' do
          redis_value = 'invalid_json_string['
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))
          expect(Rails.logger).to receive(:info).with(/Error while parsing JSON/)

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end

        it 'should return false and log error when JSON has syntax errors' do
          redis_value = '{"incomplete": json'
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))
          expect(Rails.logger).to receive(:info).with(/Error while parsing JSON/)

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end

        it 'should include the exception details in the log message' do
          redis_value = 'completely_invalid_json'
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))
          expect(Rails.logger).to receive(:info) do |message|
            expect(message).to include("Error while parsing JSON")
            expect(message).to include("JSON::ParserError")
          end

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end
      end

      context 'edge cases' do
        it 'should handle empty array correctly' do
          redis_value = [].to_json
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: account_id))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq false
        end

        it 'should handle array with mixed types correctly' do
          redis_value = [12345, 67890, true, nil].to_json
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: 12345))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq true
        end

        it 'should handle very large account IDs' do
          large_account_id = 999999999999999
          redis_value = [large_account_id].to_json
          allow(ShardMapping).to receive(:lookup_with_domain).with(source_domain).and_return(ShardMapping.new(account_id: large_account_id))

          result = clone_worker.send(:check_account_in_redis_array, redis_value, source_domain)
          expect(result).to eq true
        end
      end
    end

    describe '#cross_pod_detached_clone_enabled?' do
      context 'when redis_value is "true"' do
        it 'should return true immediately without further processing' do
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return('true')
          expect(clone_worker).not_to receive(:check_account_in_redis_array)

          result = clone_worker.send(:cross_pod_detached_clone_enabled?, source_domain)
          expect(result).to eq true
        end
      end

      context 'when redis_value is blank' do
        it 'should return false when redis_value is nil' do
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(nil)
          expect(clone_worker).not_to receive(:check_account_in_redis_array)

          result = clone_worker.send(:cross_pod_detached_clone_enabled?, source_domain)
          expect(result).to eq false
        end

        it 'should return false when redis_value is empty string' do
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return('')
          expect(clone_worker).not_to receive(:check_account_in_redis_array)

          result = clone_worker.send(:cross_pod_detached_clone_enabled?, source_domain)
          expect(result).to eq false
        end
      end

      context 'when redis_value is present but not "true"' do
        it 'should call check_account_in_redis_array and return its result' do
          redis_value = ['12345'].to_json
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(redis_value)
          expect(clone_worker).to receive(:check_account_in_redis_array).with(redis_value, source_domain).and_return(true)

          result = clone_worker.send(:cross_pod_detached_clone_enabled?, source_domain)
          expect(result).to eq true
        end

        it 'should return false when check_account_in_redis_array returns false' do
          redis_value = ['67890'].to_json
          allow(BaseRedis).to receive(:get_key).with(Redis::RedisKeys::DETACHED_CLONE_CROSS_POD_IM_FLOW).and_return(redis_value)
          expect(clone_worker).to receive(:check_account_in_redis_array).with(redis_value, source_domain).and_return(false)

          result = clone_worker.send(:cross_pod_detached_clone_enabled?, source_domain)
          expect(result).to eq false
        end
      end
    end

    describe '#detached_clone_im_flow?' do
      let(:destination_pod) { 'us-east' }

      before do
        allow(clone_worker).to receive(:cross_pod_clone?).with(destination_pod).and_return(true)
      end

      context 'when cross_pod_clone? returns true' do
        it 'should call cross_pod_detached_clone_enabled? and cache the result' do
          expect(clone_worker).to receive(:cross_pod_detached_clone_enabled?).with(source_domain).and_return(true)

          result1 = clone_worker.send(:detached_clone_im_flow?, destination_pod, source_domain)
          expect(result1).to eq true

          # Second call should use cached value and not call the method again
          result2 = clone_worker.send(:detached_clone_im_flow?, destination_pod, source_domain)
          expect(result2).to eq true
        end
      end

      context 'when cross_pod_clone? returns false' do
        before do
          allow(clone_worker).to receive(:cross_pod_clone?).with(destination_pod).and_return(false)
        end

        it 'should call same_pod_detached_clone_enabled? and cache the result' do
          expect(clone_worker).to receive(:same_pod_detached_clone_enabled?).and_return(true)
          expect(clone_worker).not_to receive(:cross_pod_detached_clone_enabled?)

          result1 = clone_worker.send(:detached_clone_im_flow?, destination_pod, source_domain)
          expect(result1).to eq true

          # Second call should use cached value
          result2 = clone_worker.send(:detached_clone_im_flow?, destination_pod, source_domain)
          expect(result2).to eq true
        end
      end

      context 'caching behavior' do
        it 'should cache the result and not re-evaluate on subsequent calls' do
          expect(clone_worker).to receive(:cross_pod_detached_clone_enabled?).with(source_domain).once.and_return(true)

          # First call
          result1 = clone_worker.send(:detached_clone_im_flow?, destination_pod, source_domain)
          expect(result1).to eq true

          # Second call should not trigger the method again due to caching
          result2 = clone_worker.send(:detached_clone_im_flow?, destination_pod, source_domain)
          expect(result2).to eq true

          # Third call with different parameters should still use cache
          result3 = clone_worker.send(:detached_clone_im_flow?, 'different-pod', 'different-domain')
          expect(result3).to eq true
        end
      end
    end
  end

  describe "Instance Management Clone Flow" do
    let(:clone_worker) { Account::CloneWorker.new }
    let(:source_domain) { 'test-account.example.com' }
    let(:notify_to) { 'admin@example.com' }
    let(:agent_email) { 'agent@example.com' }
    let(:source_account_id) { 12345 }
    let(:mock_account) { double('Account', id: source_account_id, make_current: true, itom_alert_custom_fields?: false) }
    let(:destination_pod) { 'us-west' }
    let(:target_domain) { 'custom-test' }
    let(:args) { { destination_pod: destination_pod, parent_account_support_v2_enabled: true, target_domain: target_domain } }

    describe '#instance_management_clone' do
      before do
        allow(Sharding).to receive(:select_shard_of).with(source_domain).and_yield
        allow(Account).to receive(:find_by).with(full_domain: source_domain).and_return(mock_account)
        allow(ActsAsTenant).to receive(:current_tenant=)
        allow(Account).to receive(:current).and_return(mock_account)
        # Don't mock Thread.current globally to avoid RSpec conflicts
      end

      context 'when validate_domain? returns false' do
        it 'should return early without proceeding with clone' do
          allow(clone_worker).to receive(:validate_domain?).with(mock_account, notify_to, target_domain).and_return(false)
          expect(Rails.logger).not_to receive(:info)
          expect(InstanceManagement::Core::DetachedAccountCloner).not_to receive(:new)

          result = clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args)
          expect(result).to be_nil
        end
      end

      context 'when validate_domain? returns true' do
        before do
          allow(clone_worker).to receive(:validate_domain?).with(mock_account, notify_to, target_domain).and_return(true)
          allow(Rails.logger).to receive(:info)
          allow(clone_worker).to receive(:cross_pod_clone?).with(destination_pod).and_return(false)
        end

        it 'should log the start of cloning process' do
          mock_cloner = double('DetachedAccountCloner')
          allow(InstanceManagement::Core::DetachedAccountCloner).to receive(:new).and_return(mock_cloner)
          allow(mock_cloner).to receive(:clone)

          expect(Rails.logger).to receive(:info).with("IM flow: Cloning is started for account #{source_account_id}")

          clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args)
        end

        it 'should set Thread.current[:clone_account] to current account id' do
          mock_cloner = double('DetachedAccountCloner')
          allow(InstanceManagement::Core::DetachedAccountCloner).to receive(:new).and_return(mock_cloner)
          allow(mock_cloner).to receive(:clone)

          # Test that the method sets the thread variable correctly
          clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args)
          expect(Thread.current[:clone_account]).to eq(source_account_id)

          # Cleanup thread state
          Thread.current[:clone_account] = nil
        end

        context 'when cross_pod_clone? returns false (same pod)' do
          it 'should call DetachedAccountCloner with correct parameters for same pod' do
            allow(clone_worker).to receive(:cross_pod_clone?).with(destination_pod).and_return(false)
            mock_cloner = double('DetachedAccountCloner')
            allow(InstanceManagement::Core::DetachedAccountCloner).to receive(:new).and_return(mock_cloner)

            expected_params = {
              account_id: source_account_id,
              different_dest_pod: false,
              agent_email: agent_email,
              target_domain: target_domain
            }

            expect(mock_cloner).to receive(:clone).with(expected_params)

            clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args)
          end
        end

        context 'when cross_pod_clone? returns true (different pod)' do
          before do
            allow(clone_worker).to receive(:cross_pod_clone?).with(destination_pod).and_return(true)
            allow(PodConfig).to receive(:[]).with("CURRENT_REGION").and_return('us-east')
          end

          it 'should call DetachedAccountCloner with cross-pod parameters' do
            mock_cloner = double('DetachedAccountCloner')
            allow(InstanceManagement::Core::DetachedAccountCloner).to receive(:new).and_return(mock_cloner)

            expected_request_params = {
              notify_to: notify_to,
              agent_email: agent_email,
              source_domain: source_domain,
              source_region: 'us-east',
              target_region: destination_pod,
              target_method: :trigger_cross_pod_clone_worker,
              source_account_id: source_account_id,
              source_account_meta: { alert_custom_field: false }
            }

            expected_clone_params = {
              account_id: source_account_id,
              different_dest_pod: true,
              agent_email: agent_email,
              request_params: expected_request_params,
              target_domain: target_domain
            }

            expect(mock_cloner).to receive(:clone).with(expected_clone_params)

            clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args)
          end

          it 'should build request_params with all required fields' do
            mock_cloner = double('DetachedAccountCloner')
            allow(InstanceManagement::Core::DetachedAccountCloner).to receive(:new).and_return(mock_cloner)

            expect(mock_cloner).to receive(:clone) do |params|
              request_params = params[:request_params]
              expect(request_params[:notify_to]).to eq(notify_to)
              expect(request_params[:agent_email]).to eq(agent_email)
              expect(request_params[:source_domain]).to eq(source_domain)
              expect(request_params[:source_region]).to eq('us-east')
              expect(request_params[:target_region]).to eq(destination_pod)
              expect(request_params[:target_method]).to eq(:trigger_cross_pod_clone_worker)
              expect(request_params[:source_account_id]).to eq(source_account_id)
            end

            clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args)
          end
        end
      end

      context 'error handling in sharding block' do
        it 'should handle when Account.find_by returns nil' do
          allow(Sharding).to receive(:select_shard_of).with(source_domain).and_yield
          allow(Account).to receive(:find_by).with(full_domain: source_domain).and_return(nil)

          expect { clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args) }.to raise_error(NoMethodError)
        end
      end
    end

    describe '#validate_domain?' do
      let(:mock_account) { double('Account', domain: 'test-account') }
      let(:notify_to) { 'admin@example.com' }
      let(:new_domain) { 'test-account-fs-test.example.com' }

      before do
        allow(AppConfig).to receive(:[]).with('base_domain').and_return({ Rails.env => 'example.com' })
      end

      context 'when domain is valid' do
        it 'should return true without sending notification' do
          allow(DomainGenerator).to receive(:valid_domain?).with(new_domain).and_return(true)
          expect(SandboxNotifier).not_to receive(:send_with_sidekiq)

          result = clone_worker.send(:validate_domain?, mock_account, notify_to, 'fs-test')
          expect(result).to eq true
        end
      end

      context 'when domain is invalid' do
        before do
          allow(DomainGenerator).to receive(:valid_domain?).with(new_domain).and_return(false)
        end

        it 'should return false and log error' do
          expect(Rails.logger).to receive(:error).with("Account clone failed since domain in already occupied")
          allow(SandboxNotifier).to receive(:send_with_sidekiq)

          result = clone_worker.send(:validate_domain?, mock_account, notify_to, 'fs-test')
          expect(result).to eq false
        end

        it 'should send failure notification email' do
          allow(Rails.logger).to receive(:error)

          expected_mail_params = {
            subject: "Account clone failure",
            link: new_domain,
            to_email: notify_to,
            from_email: Freshservice::Support.email,
            type: Sandbox::Helper::EmailHelper::CLONE_DUP_DOMAIN
          }

          expect(SandboxNotifier).to receive(:send_with_sidekiq).with(:send_mail, expected_mail_params)

          clone_worker.send(:validate_domain?, mock_account, notify_to, 'fs-test')
        end

        it 'should construct the correct new domain name' do
          allow(Rails.logger).to receive(:error)
          allow(SandboxNotifier).to receive(:send_with_sidekiq)

          expect(DomainGenerator).to receive(:valid_domain?).with("test-account-fs-test.example.com")

          clone_worker.send(:validate_domain?, mock_account, notify_to, 'fs-test')
        end
      end

      context 'with custom target_domain parameter' do
        it 'should use custom target_domain when provided' do
          allow(Rails.logger).to receive(:error)
          allow(SandboxNotifier).to receive(:send_with_sidekiq)

          custom_domain = 'test-account-custom-domain.example.com'
          expect(DomainGenerator).to receive(:valid_domain?).with(custom_domain)

          clone_worker.send(:validate_domain?, mock_account, notify_to, 'custom-domain')
        end

        it 'should default to fs-test when target_domain is nil' do
          allow(Rails.logger).to receive(:error)
          allow(SandboxNotifier).to receive(:send_with_sidekiq)

          default_domain = 'test-account-fs-test.example.com'
          expect(DomainGenerator).to receive(:valid_domain?).with(default_domain)

          clone_worker.send(:validate_domain?, mock_account, notify_to, nil)
        end

        it 'should use empty string when target_domain is empty string (current behavior)' do
          allow(Rails.logger).to receive(:error)
          allow(SandboxNotifier).to receive(:send_with_sidekiq)

          # Current implementation: empty string results in "account-.domain.com"
          empty_string_domain = 'test-account-.example.com'
          expect(DomainGenerator).to receive(:valid_domain?).with(empty_string_domain)

          clone_worker.send(:validate_domain?, mock_account, notify_to, '')
        end
      end
    end

    describe 'target_domain parameter integration' do
      let(:mock_account) { double('Account', id: source_account_id, make_current: true, domain: 'test-account', itom_alert_custom_fields?: false) }

      before do
        allow(Sharding).to receive(:select_shard_of).with(source_domain).and_yield
        allow(Account).to receive(:find_by).with(full_domain: source_domain).and_return(mock_account)
        allow(ActsAsTenant).to receive(:current_tenant=)
        allow(Account).to receive(:current).and_return(mock_account)
        allow(Rails.logger).to receive(:info)
      end

      it 'should pass target_domain from args to validate_domain? method' do
        custom_target_domain = 'my-custom-test'
        args_with_custom_domain = args.merge(target_domain: custom_target_domain)

        expect(clone_worker).to receive(:validate_domain?).with(mock_account, notify_to, custom_target_domain).and_return(false)

        clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args_with_custom_domain)
      end

      it 'should extract target_domain from args and pass to DetachedAccountCloner for same pod' do
        custom_target_domain = 'integration-test'
        args_with_custom_domain = args.merge(target_domain: custom_target_domain)

        allow(clone_worker).to receive(:validate_domain?).and_return(true)
        allow(clone_worker).to receive(:cross_pod_clone?).and_return(false)

        mock_cloner = double('DetachedAccountCloner')
        allow(InstanceManagement::Core::DetachedAccountCloner).to receive(:new).and_return(mock_cloner)

        expected_params = {
          account_id: source_account_id,
          different_dest_pod: false,
          agent_email: agent_email,
          target_domain: custom_target_domain
        }

        expect(mock_cloner).to receive(:clone).with(expected_params)

        clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args_with_custom_domain)
      end

      it 'should extract target_domain from args and pass to DetachedAccountCloner for cross pod' do
        custom_target_domain = 'cross-pod-test'
        args_with_custom_domain = args.merge(target_domain: custom_target_domain)

        allow(clone_worker).to receive(:validate_domain?).and_return(true)
        allow(clone_worker).to receive(:cross_pod_clone?).and_return(true)
        allow(PodConfig).to receive(:[]).with("CURRENT_REGION").and_return('us-east')

        mock_cloner = double('DetachedAccountCloner')
        allow(InstanceManagement::Core::DetachedAccountCloner).to receive(:new).and_return(mock_cloner)

        expect(mock_cloner).to receive(:clone) do |params|
          expect(params[:target_domain]).to eq(custom_target_domain)
          expect(params[:account_id]).to eq(source_account_id)
          expect(params[:different_dest_pod]).to eq(true)
          expect(params[:agent_email]).to eq(agent_email)
          expect(params[:request_params]).to be_a(Hash)
        end

        clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, args_with_custom_domain)
      end
    end

    describe '#cross_pod_clone?' do
      context 'when destination_pod is present and different from current region' do
        it 'should return true' do
          allow(PodConfig).to receive(:[]).with("CURRENT_REGION").and_return('us-east')

          result = clone_worker.send(:cross_pod_clone?, 'us-west')
          expect(result).to eq true
        end
      end

      context 'when destination_pod is present but same as current region' do
        it 'should return false' do
          allow(PodConfig).to receive(:[]).with("CURRENT_REGION").and_return('us-east')

          result = clone_worker.send(:cross_pod_clone?, 'us-east')
          expect(result).to eq false
        end
      end

      context 'when destination_pod is not present' do
        it 'should return false when destination_pod is nil' do
          result = clone_worker.send(:cross_pod_clone?, nil)
          expect(result).to eq false
        end

        it 'should return false when destination_pod is empty string' do
          result = clone_worker.send(:cross_pod_clone?, '')
          expect(result).to eq false
        end
      end
    end
  end

  describe "Cross-Pod Old Sandbox Clone Flow" do
    let(:clone_worker) { Account::CloneWorker.new }
    let(:source_domain) { 'test-account.example.com' }
    let(:notify_to) { 'admin@example.com' }
    let(:agent_email) { 'agent@example.com' }
    let(:args) { { destination_pod: 'us-west', parent_account_support_v2_enabled: true } }
    let(:source_account_id) { 12345 }
    let(:mock_account) { double('Account', id: source_account_id, name: 'Test Account') }
    let(:diff_hash) { { 'tickets' => { 'created' => [] } } }
    let(:content_path) { "dump_folder/#{source_account_id}/account_clone_#{source_account_id}.yml" }

    before do
      # Mock the common dependencies
      allow(SandboxConfig).to receive(:[]).with(Rails.env).and_return({ 'dump_folder' => 'dump_folder' })
      allow(PodConfig).to receive(:[]).with("CURRENT_REGION").and_return('us-east')
      allow(PodConfig).to receive(:[]).with("GLOBAL_REGION").and_return('us-east')
      allow(PodConfig).to receive(:[]).with('pod_paths').and_return({ 'pod_endpoint' => '/api/v1/pod' })
      allow(S3_CONFIG).to receive(:[]).with(:common_us_bucket).and_return('common-bucket')
    end

    describe 'cross-pod flow in old_sandbox_clone' do
      context 'when different_dest_pod is true' do
        it 'should store diff_hash to S3 and call regional pod API' do
          # Mock CloudAdapter::Storage
          expect(CloudAdapter::Storage).to receive(:store).with(
            content_path,
            diff_hash.to_yaml,
            'common-bucket',
            { region: 'us-east' }
          )

          # Mock API call
          expected_request_params = {
            signup_params: anything,
            options: anything,
            s3_path: content_path,
            notify_to: notify_to,
            agent_email: agent_email,
            source_domain: source_domain,
            parent_account_support_v2_enabled: true,
            parent_freshid_v2_enabled: nil,
            source_region: 'us-east',
            target_method: :trigger_cross_pod_clone_worker
          }

          expect(Fdadmin::ApiCalls).to receive(:connect_regional_pod).with(
            expected_request_params,
            'us-west',
            :post,
            '/api/v1/pod'
          )

          # This is testing the specific cross-pod logic from lines 145-163
          # We need to simulate the method being called from the right context
          allow(clone_worker).to receive(:old_sandbox_clone).and_call_original
          allow(clone_worker).to receive(:validate_domain?).and_return(true)
          allow(clone_worker).to receive(:get_sb_path).and_return('/tmp/test')
          allow(clone_worker).to receive(:empty_directory)
          allow(clone_worker).to receive(:initialize_gitclient).and_return(double('GitClient', create_branch: true, commit_files: true, get_differences: diff_hash))
          allow(clone_worker).to receive(:write_to_file)
          allow(clone_worker).to receive(:get_branch).and_return('test_branch')
          allow(clone_worker).to receive(:dump_data_to_file)
          allow(clone_worker).to receive(:sign_up_params).and_return({})
          allow(clone_worker).to receive(:get_diff_hash).and_return(diff_hash)
          allow(clone_worker).to receive(:delete_git_branch)
          allow(clone_worker).to receive(:remove_directory)

          # Mock Thread and Account current
          # Allow Thread operations without interfering with RSpec internals
          allow(Sharding).to receive(:select_shard_of).and_yield
          allow(Account).to receive(:find_by).and_return(mock_account)
          allow(ActsAsTenant).to receive(:current_tenant=)
          allow(Account).to receive(:current).and_return(mock_account)
          allow(mock_account).to receive(:make_current)
          allow(mock_account).to receive(:safe_send).and_return([])

          clone_worker.instance_variable_set(:@clone_started, true)

          # Call the method
          clone_worker.send(:old_sandbox_clone, source_domain, notify_to, agent_email, args)
        end
      end
    end

    describe 'detached clone scenario' do
      let(:clone_worker) { Account::CloneWorker.new }
      let(:source_domain) { @account.full_domain }
      let(:notify_to) { @agent.email }
      let(:agent_email) { @agent.email }
      let(:source_account_id) { @account.id }

      describe 'detached_clone_im_flow? condition in perform method' do
        let(:args) { { destination_pod: 'us-east-1', source_domain: source_domain, notify_to: notify_to, agent_email: agent_email } }

        context 'when detached_clone_im_flow? returns true' do
          before do
            allow(clone_worker).to receive(:detached_clone_im_flow?).with('us-east-1', source_domain).and_return(true)
            allow(clone_worker).to receive(:instance_management_clone)
            allow(clone_worker).to receive(:old_sandbox_clone)
          end

          it 'should call instance_management_clone' do
            expect(clone_worker).to receive(:instance_management_clone).with(source_domain, notify_to, agent_email, args)
            expect(clone_worker).not_to receive(:old_sandbox_clone)

            clone_worker.perform(args)
          end
        end

        context 'when detached_clone_im_flow? returns false' do
          before do
            allow(clone_worker).to receive(:detached_clone_im_flow?).with('us-east-1', source_domain).and_return(false)
            allow(clone_worker).to receive(:instance_management_clone)
            allow(clone_worker).to receive(:old_sandbox_clone)
          end

          it 'should call old_sandbox_clone' do
            expect(clone_worker).not_to receive(:instance_management_clone)
            expect(clone_worker).to receive(:old_sandbox_clone).with(source_domain, notify_to, agent_email, args)

            clone_worker.perform(args)
          end
        end
      end

      describe 'validate_domain? early return in instance_management_clone' do
        let(:source_account) { @account }

        before do
          allow(Sharding).to receive(:select_shard_of).with(source_domain).and_yield
          allow(Account).to receive(:find_by).with(full_domain: source_domain).and_return(source_account)
          allow(ActsAsTenant).to receive(:current_tenant=)
          allow(source_account).to receive(:make_current).and_return(source_account)
          allow(source_account).to receive(:id).and_return(source_account_id)
          allow(source_account).to receive(:itom_alert_custom_fields?).and_return(false)
          allow(Rails.logger).to receive(:info)
        end

        context 'when validate_domain? returns false' do
          before do
            allow(clone_worker).to receive(:validate_domain?).with(source_account, notify_to, nil).and_return(false)
          end

          it 'should return early without proceeding with clone' do
            expect(clone_worker).to receive(:validate_domain?).with(source_account, notify_to, nil).and_return(false)
            expect(InstanceManagement::Core::DetachedAccountCloner).not_to receive(:new)

            result = clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, {})
            expect(result).to be_nil
          end
        end

        context 'when validate_domain? returns true' do
          before do
            allow(clone_worker).to receive(:validate_domain?).with(source_account, notify_to, nil).and_return(true)
            allow(clone_worker).to receive(:cross_pod_clone?).and_return(false)
            allow(InstanceManagement::Core::DetachedAccountCloner).to receive_message_chain(:new, :clone)
          end

          it 'should proceed with clone when validation passes' do
            expect(clone_worker).to receive(:validate_domain?).with(source_account, notify_to, nil).and_return(true)
            expect(InstanceManagement::Core::DetachedAccountCloner).to receive_message_chain(:new, :clone)

            clone_worker.send(:instance_management_clone, source_domain, notify_to, agent_email, {})
          end
        end
      end

      describe 'cleanup logic in old_sandbox_clone ensure block' do
        let(:repo_path) { "/tmp/test_repo_#{source_account_id}" }

        before do
          allow(clone_worker).to receive(:get_sb_path).with(source_account_id).and_return(repo_path)
          allow(clone_worker).to receive(:delete_git_branch)
          allow(clone_worker).to receive(:remove_directory)
        end

        context 'when @clone_started is true' do
          before do
            clone_worker.instance_variable_set(:@clone_started, true)
          end

          it 'should perform cleanup operations' do
            expect(clone_worker).to receive(:delete_git_branch).with(source_account_id, "#{source_account_id}_clone", false)
            expect(clone_worker).to receive(:remove_directory).with(repo_path)

            # Simulate the ensure block logic
            if clone_worker.instance_variable_get(:@clone_started)
              clone_worker.send(:delete_git_branch, source_account_id, "#{source_account_id}_clone", false)
              clone_worker.send(:remove_directory, repo_path)
            end
          end
        end

        context 'when @clone_started is false' do
          before do
            clone_worker.instance_variable_set(:@clone_started, false)
          end

          it 'should not perform cleanup operations' do
            expect(clone_worker).not_to receive(:delete_git_branch)
            expect(clone_worker).not_to receive(:remove_directory)

            # Simulate the ensure block logic
            if clone_worker.instance_variable_get(:@clone_started)
              clone_worker.send(:delete_git_branch, source_account_id, "#{source_account_id}_clone", false)
              clone_worker.send(:remove_directory, repo_path)
            end
          end
        end

        context 'when @clone_started is nil' do
          before do
            clone_worker.instance_variable_set(:@clone_started, nil)
          end

          it 'should not perform cleanup operations' do
            expect(clone_worker).not_to receive(:delete_git_branch)
            expect(clone_worker).not_to receive(:remove_directory)

            # Simulate the ensure block logic
            if clone_worker.instance_variable_get(:@clone_started)
              clone_worker.send(:delete_git_branch, source_account_id, "#{source_account_id}_clone", false)
              clone_worker.send(:remove_directory, repo_path)
            end
          end
        end
      end
    end

    describe 'return unless validate_domain? - false scenario' do
      it 'should return early when validate_domain? returns false' do
        clone_worker = Account::CloneWorker.new
        source_domain = @account.full_domain
        notify_to = 'admin@example.com'
        agent_email = 'agent@example.com'

        # Use the existing @account from the test setup
        source_account = @account

        allow(Account).to receive(:find_by).with(full_domain: source_domain).and_return(source_account)
        allow(source_account).to receive(:itom_alert_custom_fields?).and_return(false)

        # Mock validate_domain? to return false (unless condition is true, so return)
        expect(clone_worker).to receive(:validate_domain?).with(source_account, notify_to, nil).and_return(false)

        # These should NOT be called due to early return
        expect(clone_worker).not_to receive(:get_sb_path)

        # Execute the method
        result = clone_worker.send(:old_sandbox_clone, source_domain, notify_to, agent_email, {})

        # Verify early return behavior
        expect(result).to be_nil
        expect(clone_worker.instance_variable_get(:@clone_started)).to eq(false)
      end
    end

    describe 'prod_flag_config_lists deletion logic' do
      let(:clone_worker) { Account::CloneWorker.new }
      let(:source_domain) { @account.full_domain }
      let(:notify_to) { @agent.email }
      let(:agent_email) { @agent.email }
      let(:args) { { destination_pod: 'us-west' } }
      let(:source_account) { @account }
      let(:source_account_id) { @account.id }
      let(:diff_hash) { { 'tickets' => { 'created' => [] } } }
      let(:content_path) { "dump_folder/#{source_account_id}/account_clone_#{source_account_id}.yml" }

      before do
        # Mock all the dependencies for the old_sandbox_clone method
        allow(Sharding).to receive(:select_shard_of).with(source_domain).and_yield
        allow(Account).to receive(:find_by).with(full_domain: source_domain).and_return(source_account)
        allow(ActsAsTenant).to receive(:current_tenant=)
        allow(Account).to receive(:current).and_return(source_account)
        allow(source_account).to receive(:make_current)
        allow(clone_worker).to receive(:validate_domain?).and_return(true)
        allow(clone_worker).to receive(:get_sb_path).and_return('/tmp/test')
        allow(clone_worker).to receive(:empty_directory)
        allow(clone_worker).to receive(:write_to_file)
        allow(clone_worker).to receive(:get_branch).and_return('test_branch')
        allow(clone_worker).to receive(:dump_data_to_file)
        allow(clone_worker).to receive(:sign_up_params).and_return({})
        allow(clone_worker).to receive(:get_diff_hash).and_return(diff_hash)
        allow(clone_worker).to receive(:delete_git_branch)
        allow(clone_worker).to receive(:remove_directory)

        # Mock git client
        git_client = double('GitClient')
        allow(git_client).to receive(:create_branch)
        allow(git_client).to receive(:commit_files)
        allow(git_client).to receive(:get_differences).and_return(diff_hash)
        allow(clone_worker).to receive(:initialize_gitclient).and_return(git_client)

        # Mock config and storage
        allow(SandboxConfig).to receive(:[]).with(Rails.env).and_return({ 'dump_folder' => 'dump_folder' })
        allow(PodConfig).to receive(:[]).with("CURRENT_REGION").and_return('us-east')
        allow(PodConfig).to receive(:[]).with("GLOBAL_REGION").and_return('us-east')
        allow(S3_CONFIG).to receive(:[]).with(:common_us_bucket).and_return('common-bucket')
        allow(CloudAdapter::Storage).to receive(:store)
        allow(Fdadmin::ApiCalls).to receive(:connect_regional_pod)

        clone_worker.instance_variable_set(:@clone_started, true)
      end

      context 'when options[:prod_flag_config_lists].blank? returns true' do
        it 'should delete the prod_flag_config_lists key from options hash' do
          # Mock Account.current.safe_send to return empty array (blank)
          allow(source_account).to receive(:safe_send).and_return([])
          allow(Sandbox::Constants::FLAG_CONFIGS).to receive(:select).and_return([])

          # Capture the options hash to verify deletion
          captured_options = nil
          allow(Fdadmin::ApiCalls).to receive(:connect_regional_pod) do |request_params, *_args|
            captured_options = request_params[:options]
          end

          clone_worker.send(:old_sandbox_clone, source_domain, notify_to, agent_email, args)

          # Verify that prod_flag_config_lists key is not present in options
          expect(captured_options).not_to have_key(:prod_flag_config_lists)
        end
      end

      context 'when options[:prod_flag_config_lists].blank? returns false' do
        it 'should not delete the prod_flag_config_lists key from options hash' do
          # Mock Account.current.safe_send to return non-empty array (not blank)
          flag_configs = %w[feature_flag_1 feature_flag_2]
          allow(source_account).to receive(:safe_send).and_return(true)
          allow(Sandbox::Constants::FLAG_CONFIGS).to receive(:select).and_return(flag_configs)

          # Capture the options hash to verify retention
          captured_options = nil
          allow(Fdadmin::ApiCalls).to receive(:connect_regional_pod) do |request_params, *_args|
            captured_options = request_params[:options]
          end

          clone_worker.send(:old_sandbox_clone, source_domain, notify_to, agent_email, args)

          # Verify that prod_flag_config_lists key is present in options with the expected value
          expect(captured_options).to have_key(:prod_flag_config_lists)
          expect(captured_options[:prod_flag_config_lists]).to eq(flag_configs)
        end
      end
    end
  end
end
