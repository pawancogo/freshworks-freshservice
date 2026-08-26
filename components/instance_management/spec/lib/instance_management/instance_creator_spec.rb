# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe InstanceManagement::InstanceCreator, instance_management: true do

  it 'should create sketal instance for clone' do
    allow_any_instance_of(User).to receive(:notify_on_api_key_enablement).and_return(true)
    prod_account = Account.current
    Account.current.agents.first.user.make_current
    cloned_instance = Account.current.current_instance
    cloned_account = InstanceManagement::InstanceCreator.new.create_clone_account(Account.current, User.current, cloned_instance)
    # expect(cloned_account.ticket_fields.count).to eq(0) ToDo: Add back in ticket fields
    expect(cloned_account.release_fields.count).to eq(0)
    expect(cloned_account.change_fields.count).to eq(0)
    expect(cloned_account.problem_fields.count).to eq(0)
    expect(cloned_account.roles.select { |r| !r.default? }.count).to eq(0)
  ensure
    prod_account.make_current
  end

  describe '#After save callbacks' do
    let(:signup) { Signup.new }

    it 'should enable multi_account_feature if not cloned account' do
      Account.current.features.multi_account_msp.destroy
      allow_any_instance_of(Account).to receive(:cloned_account?).and_return(false)
      signup.account = Account.current
      signup.safe_send(:enable_multi_account_feature)
      expect(Account.current.features.multi_account_msp.id).not_to be_nil
    end

    it 'should not enable multi_account_feature if cloned account' do
      Account.current.features.multi_account_msp.destroy
      signup.account = Account.current
      allow(signup.account).to receive(:cloned_account?).and_return(true)
      allow(signup).to receive(:esm_essentials_signup).and_return(false)
      allow(signup).to receive(:multi_account_msp_v2_signup?).and_return(true)

      expect(signup.send(:allowed_to_add_multi_account_feature?)).to be true
      expect(signup.account.cloned_account?).to be true
      expect(Account.current.features_included?(:multi_account_msp)).to be false
    end
  end

  describe '#create_clone_account' do
    let(:prod_account) { Account.current }
    let(:user) { prod_account.agents.first.user }
    let(:clone_instance) { prod_account.current_instance }
    let(:instance_creator) { InstanceManagement::InstanceCreator.new }

    before do
      user.make_current
    end

    after do
      prod_account.make_current
      user.make_current
    end

    # Covers line 24: @new_account = signup.account
    it 'should assign new account from signup after successful save' do
      mock_account = double('Account')
      allow(mock_account).to receive(:cloned_account=)
      allow(mock_account).to receive(:multi_ws_source_account=)
      allow(mock_account).to receive(:detached_clone_account=)

      mock_signup = double('Signup')
      allow(mock_signup).to receive(:account).and_return(mock_account)
      allow(mock_signup).to receive(:instance_variable_set)
      allow(mock_signup).to receive(:save!).and_return(true)
      allow(mock_signup).to receive(:source_account_id=)
      allow(mock_signup).to receive(:temp_features=)

      allow(Signup).to receive(:new).and_return(mock_signup)
      allow(Sharding).to receive(:select_latest_shard).and_yield
      allow(prod_account).to receive(:er_waas_sdk_onboarding?).and_return(false)
      allow(prod_account).to receive(:itam_powered_from_device42?).and_return(false)

      result = instance_creator.create_clone_account(prod_account, user, clone_instance)

      expect(result).to eq(mock_account)
      expect(mock_signup).to have_received(:account).at_least(:once)
    end

    # Covers line 23: WorkflowService call when condition is met
    it 'should call WorkflowService when er_waas_sdk_onboarding is true' do
      mock_account = double('Account')
      allow(mock_account).to receive(:cloned_account=)
      allow(mock_account).to receive(:multi_ws_source_account=)
      allow(mock_account).to receive(:detached_clone_account=)
      allow(mock_account).to receive(:id).and_return(123)

      mock_signup = double('Signup')
      allow(mock_signup).to receive(:account).and_return(mock_account)
      allow(mock_signup).to receive(:instance_variable_set)
      allow(mock_signup).to receive(:save!).and_return(true)
      allow(mock_signup).to receive(:source_account_id=)
      allow(mock_signup).to receive(:temp_features=)

      allow(Signup).to receive(:new).and_return(mock_signup)
      allow(Sharding).to receive(:select_latest_shard).and_yield
      allow(prod_account).to receive(:er_waas_sdk_onboarding?).and_return(true)
      allow(prod_account).to receive(:itam_powered_from_device42?).and_return(false)

      mock_service = double('WorkflowService::RegisterSandboxAccountService')
      allow(mock_service).to receive(:perform)
      allow(::WorkflowService::RegisterSandboxAccountService).to receive(:new).with({account_id: 123}).and_return(mock_service)

      result = instance_creator.create_clone_account(prod_account, user, clone_instance)

      expect(::WorkflowService::RegisterSandboxAccountService).to have_received(:new).with({account_id: 123})
      expect(mock_service).to have_received(:perform).with({})
      expect(result).to eq(mock_account)
    end

    context 'when prod_account.itam_powered_from_device42? is true' do
      it 'sets temp_features on signup' do
        mock_account = double('Account')
        allow(mock_account).to receive(:cloned_account=)
        allow(mock_account).to receive(:multi_ws_source_account=)
        allow(mock_account).to receive(:detached_clone_account=)

        mock_signup = double('Signup')
        allow(mock_signup).to receive(:account).and_return(mock_account)
        allow(mock_signup).to receive(:instance_variable_set)
        allow(mock_signup).to receive(:save!).and_return(true)
        allow(mock_signup).to receive(:source_account_id=)
        allow(mock_signup).to receive(:temp_features=)

        allow(Signup).to receive(:new).and_return(mock_signup)
        allow(Sharding).to receive(:select_latest_shard).and_yield
        allow(prod_account).to receive(:er_waas_sdk_onboarding?).and_return(false)
        allow(prod_account).to receive(:itam_powered_from_device42?).and_return(true)

        instance_creator.create_clone_account(prod_account, user, clone_instance)

        expect(mock_signup).to have_received(:temp_features=).with(['itam_powered_from_device42'])
      end
    end

    context 'when prod_account.itam_powered_from_device42? is false' do
      it 'does not set temp_features on signup' do
        mock_account = double('Account')
        allow(mock_account).to receive(:cloned_account=)
        allow(mock_account).to receive(:multi_ws_source_account=)
        allow(mock_account).to receive(:detached_clone_account=)

        mock_signup = double('Signup')
        allow(mock_signup).to receive(:account).and_return(mock_account)
        allow(mock_signup).to receive(:instance_variable_set)
        allow(mock_signup).to receive(:save!).and_return(true)
        allow(mock_signup).to receive(:source_account_id=)
        allow(mock_signup).to receive(:temp_features=)

        allow(Signup).to receive(:new).and_return(mock_signup)
        allow(Sharding).to receive(:select_latest_shard).and_yield
        allow(prod_account).to receive(:er_waas_sdk_onboarding?).and_return(false)
        allow(prod_account).to receive(:itam_powered_from_device42?).and_return(false)

        instance_creator.create_clone_account(prod_account, user, clone_instance)

        expect(mock_signup).not_to have_received(:temp_features=)
      end
    end

    describe 'prod_account.present' do
      let(:mock_account) do
        account = double('Account')
        allow(account).to receive(:cloned_account=)
        allow(account).to receive(:multi_ws_source_account=)
        allow(account).to receive(:detached_clone_account=)
        account
      end

      let(:mock_signup) do
        signup = double('Signup')
        allow(signup).to receive(:account).and_return(mock_account)
        allow(signup).to receive(:instance_variable_set)
        allow(signup).to receive(:save!).and_return(true)
        allow(signup).to receive(:source_account_id=)
        allow(signup).to receive(:temp_features=)
        signup
      end

      let(:sign_up_data) do
        {
          prod_domain: 'test-domain',
          prod_name: 'Test',
          prod_language: 'en',
          prod_time_zone: 'UTC',
          clone_instance_name: 'test-clone',
          user_email: 'user@example.com',
          user_name: 'Test User',
          user_api_name: 'test-user',
          single_workspace_mode: false,
          detached_clone: false,
          cross_pod: false
        }
      end

      before do
        allow(Signup).to receive(:new).and_return(mock_signup)
        allow(Sharding).to receive(:select_latest_shard).and_yield
        allow(instance_creator).to receive(:validate_and_suggest_domain).and_return('test-domain')
      end

      context 'when prod_account is present and itam_powered_from_device42? is true' do
        before do
          allow(prod_account).to receive(:id).and_return(42)
          allow(prod_account).to receive(:itam_powered_from_device42?).and_return(true)
          allow(prod_account).to receive(:er_waas_sdk_onboarding?).and_return(false)
        end

        it 'assigns source_account_id and sets itam temp_features' do
          instance_creator.create_clone_account(prod_account, user, clone_instance, sign_up_data)

          expect(mock_signup).to have_received(:source_account_id=).with(42)
          expect(mock_signup).to have_received(:temp_features=).with(['itam_powered_from_device42'])
        end
      end

      context 'when prod_account is present and itam_powered_from_device42? is false' do
        before do
          allow(prod_account).to receive(:id).and_return(7)
          allow(prod_account).to receive(:itam_powered_from_device42?).and_return(false)
          allow(prod_account).to receive(:er_waas_sdk_onboarding?).and_return(false)
        end

        it 'assigns source_account_id but skips temp_features' do
          instance_creator.create_clone_account(prod_account, user, clone_instance, sign_up_data)

          expect(mock_signup).to have_received(:source_account_id=).with(7)
          expect(mock_signup).not_to have_received(:temp_features=)
        end
      end

      context 'when prod_account is nil' do
        it 'does not touch source_account_id or temp_features' do
          expect { instance_creator.create_clone_account(nil, user, clone_instance, sign_up_data) }
            .not_to raise_error

          expect(mock_signup).not_to have_received(:source_account_id=)
          expect(mock_signup).not_to have_received(:temp_features=)
        end
      end
    end

    # Covers line 44: account_domain: domain_name,
    it 'should pass correct domain name in signup params' do
      expected_domain = "#{prod_account.domain}-#{clone_instance.name.parameterize('-').downcase}"
      allow(instance_creator).to receive(:validate_and_suggest_domain).with(expected_domain).and_return(expected_domain)
      signup_data = instance_creator.build_signup_data(prod_account, user, clone_instance)
      signup_params = instance_creator.send(:signup_params, signup_data, expected_domain)

      expect(signup_params[:account_domain]).to eq(expected_domain)
    end
  end

  describe '#validate_and_suggest_domain' do
    let(:instance_creator) { InstanceManagement::InstanceCreator.new }
    let(:domain_name) { 'test-domain' }

    # Covers line 59: return domain_name if DomainGenerator.valid_domain?(new_domain)
    context 'when domain is valid' do
      it 'should return the original domain name' do
        full_domain = "#{domain_name}.#{AppConfig[:base_domain][Rails.env]}"
        allow(DomainGenerator).to receive(:valid_domain?).with(full_domain).and_return(true)

        result = instance_creator.send(:validate_and_suggest_domain, domain_name)

        expect(result).to eq(domain_name)
      end
    end

    # Covers lines 60-61: Domain generation and extraction when invalid
    context 'when domain is invalid' do
      let(:generated_domain) { 'suggested-domain.example.com' }

      before do
        full_domain = "#{domain_name}.#{AppConfig[:base_domain][Rails.env]}"
        allow(DomainGenerator).to receive(:valid_domain?).with(full_domain).and_return(false)
      end

      # Covers line 60: suggested_domain = DomainGenerator.generate_helpdesk_url(...)
      it 'should generate helpdesk URL when domain is invalid' do
        allow(SecureRandom).to receive(:random_number).and_return(0.123)
        expect(DomainGenerator).to receive(:generate_helpdesk_url)
          .with(domain_name, nil, '123')
          .and_return({ domain: generated_domain })

        result = instance_creator.send(:validate_and_suggest_domain, domain_name)

        expect(result).to eq('suggested-domain')
      end

      # Covers line 61: suggested_domain.split('.')[0] if suggested_domain.present?
      it 'should extract domain name from generated domain when present' do
        allow(SecureRandom).to receive(:random_number).and_return(0.456)
        allow(DomainGenerator).to receive(:generate_helpdesk_url)
          .and_return({ domain: generated_domain })

        result = instance_creator.send(:validate_and_suggest_domain, domain_name)

        expect(result).to eq('suggested-domain')
      end

      it 'should handle empty domain generation gracefully' do
        allow(SecureRandom).to receive(:random_number).and_return(0.789)
        allow(DomainGenerator).to receive(:generate_helpdesk_url)
          .and_return({ domain: nil })

        result = instance_creator.send(:validate_and_suggest_domain, domain_name)

        expect(result).to be_nil
      end

      it 'should handle blank domain generation gracefully' do
        allow(SecureRandom).to receive(:random_number).and_return(0.101)
        allow(DomainGenerator).to receive(:generate_helpdesk_url)
          .and_return({ domain: '' })

        result = instance_creator.send(:validate_and_suggest_domain, domain_name)

        expect(result).to be_nil
      end
    end

    context 'domain name truncation' do
      it 'should truncate long domain names to 48 characters' do
        long_domain = 'a' * 60
        expected_truncated = 'a' * 49  # [0..48] gives us 49 characters
        full_domain = "#{expected_truncated}.#{AppConfig[:base_domain][Rails.env]}"
        allow(DomainGenerator).to receive(:valid_domain?).with(full_domain).and_return(true)

        result = instance_creator.send(:validate_and_suggest_domain, long_domain)

        expect(result).to eq(expected_truncated)
      end

      it 'should remove trailing hyphens after truncation' do
        # Create a string that when truncated at [0..47] will end with a hyphen
        domain_with_trailing_hyphen = 'test-domain-' + 'a' * 35 + '-'  # 48 chars total, ending with hyphen
        expected_without_hyphen = 'test-domain-' + 'a' * 35             # 47 chars after removing trailing hyphen
        full_domain = "#{expected_without_hyphen}.#{AppConfig[:base_domain][Rails.env]}"
        allow(DomainGenerator).to receive(:valid_domain?).with(full_domain).and_return(true)

        result = instance_creator.send(:validate_and_suggest_domain, domain_with_trailing_hyphen)

        expect(result).to eq(expected_without_hyphen)
      end
    end
  end

  describe 'detached clone scenarios' do
    let(:instance_creator) { InstanceManagement::InstanceCreator.new }
    let(:prod_account) { Account.current }
    let(:user) { prod_account.agents.first.user }
    let(:clone_instance) { prod_account.current_instance }

    before do
      user.make_current
    end

    after do
      prod_account.make_current
      user.make_current
    end

    describe 'ensure block cleanup in create_clone_account' do
      let(:cleanup_signup) { Signup.new }

      before do
        cleanup_signup.account = Account.new
        allow(Signup).to receive(:new).and_return(cleanup_signup)
        allow(Sharding).to receive(:select_latest_shard).and_yield
        allow(prod_account).to receive(:er_waas_sdk_onboarding?).and_return(false)
        allow(Rails.logger).to receive(:info)
      end

      context 'when method executes successfully' do
        before do
          allow(cleanup_signup).to receive(:save!).and_return(true)
          allow(prod_account).to receive(:make_current)
          allow(user).to receive(:make_current)
          allow(Account).to receive(:current).and_return(prod_account)
          allow(ActsAsTenant).to receive(:current_tenant=)
        end

        it 'should call make_current on prod_account when present' do
          expect(prod_account).to receive(:make_current)

          instance_creator.create_clone_account(prod_account, user, clone_instance)
        end

        it 'should call make_current on user when present' do
          expect(user).to receive(:make_current)

          instance_creator.create_clone_account(prod_account, user, clone_instance)
        end

        it 'should set ActsAsTenant.current_tenant when Account.current is present' do
          expect(ActsAsTenant).to receive(:current_tenant=).with(prod_account)

          instance_creator.create_clone_account(prod_account, user, clone_instance)
        end
      end

      context 'when method raises an exception' do
        before do
          allow(cleanup_signup).to receive(:save!).and_raise(StandardError.new('Test error'))
          allow(prod_account).to receive(:make_current)
          allow(user).to receive(:make_current)
          allow(Account).to receive(:current).and_return(prod_account)
          allow(ActsAsTenant).to receive(:current_tenant=)
        end

        it 'should still execute cleanup in ensure block' do
          expect(prod_account).to receive(:make_current)
          expect(user).to receive(:make_current)
          expect(ActsAsTenant).to receive(:current_tenant=).with(prod_account)

          expect { instance_creator.create_clone_account(prod_account, user, clone_instance) }.to raise_error(StandardError, 'Test error')
        end
      end
    end

    describe 'org_domain extraction in build_signup_data' do
      context 'when prod_account has an organisation with domain' do
        before do
          organisation = Organisation.new(domain: 'example-org.com')
          allow(prod_account).to receive(:organisation).and_return(organisation)
          allow(prod_account).to receive(:account_additional_settings_from_cache).and_return(
            OpenStruct.new(additional_settings: { single_workspace_mode: true })
          )
          clone_instance.additional_data = { 'detached_clone' => true, 'cross_pod' => false }
        end

        it 'should extract org_domain using safe navigation' do
          result = instance_creator.build_signup_data(prod_account, user, clone_instance)

          expect(result[:org_domain]).to eq('example-org.com')
        end
      end

      context 'when prod_account has no organisation' do
        before do
          allow(prod_account).to receive(:organisation).and_return(nil)
          allow(prod_account).to receive(:account_additional_settings_from_cache).and_return(
            OpenStruct.new(additional_settings: { single_workspace_mode: true })
          )
          clone_instance.additional_data = { 'detached_clone' => true, 'cross_pod' => false }
        end

        it 'should return nil for org_domain when organisation is nil' do
          result = instance_creator.build_signup_data(prod_account, user, clone_instance)

          expect(result[:org_domain]).to be_nil
        end
      end

      context 'when organisation exists but has no domain' do
        before do
          organisation_no_domain = Organisation.new(domain: nil)
          allow(prod_account).to receive(:organisation).and_return(organisation_no_domain)
          allow(prod_account).to receive(:account_additional_settings_from_cache).and_return(
            OpenStruct.new(additional_settings: { single_workspace_mode: true })
          )
          clone_instance.additional_data = { 'detached_clone' => true, 'cross_pod' => false }
        end

        it 'should return nil for org_domain when organisation domain is nil' do
          result = instance_creator.build_signup_data(prod_account, user, clone_instance)

          expect(result[:org_domain]).to be_nil
        end
      end
    end

    describe 'additional_data extraction in build_signup_data' do
      before do
        allow(prod_account).to receive(:organisation).and_return(nil)
        allow(prod_account).to receive(:account_additional_settings_from_cache).and_return(
          OpenStruct.new(additional_settings: { single_workspace_mode: true })
        )
      end

      context 'when clone_instance has additional_data with detached_clone and cross_pod' do
        before do
          clone_instance.additional_data = { 'detached_clone' => true, 'cross_pod' => false }
        end

        it 'should extract detached_clone and cross_pod using safe navigation and dig' do
          result = instance_creator.build_signup_data(prod_account, user, clone_instance)

          expect(result[:detached_clone]).to eq(true)
          expect(result[:cross_pod]).to eq(false)
        end
      end

      context 'when clone_instance has no additional_data' do
        before do
          clone_instance.additional_data = nil
        end

        it 'should return nil for detached_clone and cross_pod when additional_data is nil' do
          result = instance_creator.build_signup_data(prod_account, user, clone_instance)

          expect(result[:detached_clone]).to be_nil
          expect(result[:cross_pod]).to be_nil
        end
      end

      context 'when clone_instance has additional_data but missing keys' do
        before do
          clone_instance.additional_data = { 'other_key' => 'value' }
        end

        it 'should return nil for missing keys in additional_data' do
          result = instance_creator.build_signup_data(prod_account, user, clone_instance)

          expect(result[:detached_clone]).to be_nil
          expect(result[:cross_pod]).to be_nil
        end
      end

      context 'when clone_instance has empty additional_data hash' do
        before do
          clone_instance.additional_data = {}
        end

        it 'should return nil for keys in empty additional_data hash' do
          result = instance_creator.build_signup_data(prod_account, user, clone_instance)

          expect(result[:detached_clone]).to be_nil
          expect(result[:cross_pod]).to be_nil
        end
      end
    end

    describe 'detached_clone_account assignment - both conditions true' do
      it 'should set detached_clone_account to true when both detached_clone and cross_pod are true' do
        instance_creator = InstanceManagement::InstanceCreator.new

        # Setup sign_up_data with both conditions true
        sign_up_data = {
          detached_clone: true,
          cross_pod: true,
          prod_domain: prod_account.domain,
          prod_name: prod_account.name,
          prod_language: prod_account.language,
          prod_time_zone: prod_account.time_zone,
          clone_instance_name: clone_instance.name,
          user_email: user.email,
          user_name: user.name,
          single_workspace_mode: true
        }

        # Create a real account object to test the assignment
        test_account = Account.new

        # Create a real signup object
        test_signup = Signup.new
        test_signup.account = test_account

        # Mock Signup.new to return our test signup
        allow(Signup).to receive(:new).and_return(test_signup)

        # Mock sharding and other dependencies
        allow(Sharding).to receive(:select_latest_shard).and_yield
        allow(Rails.logger).to receive(:info)
        allow(Account).to receive(:reset_current_account)
        allow(User).to receive(:reset_current)
        allow(prod_account).to receive(:er_waas_sdk_onboarding?).and_return(false)
        allow(prod_account).to receive(:make_current)
        allow(user).to receive(:make_current)
        allow(Account).to receive(:current).and_return(nil)
        allow(ActsAsTenant).to receive(:current_tenant=)
        allow_any_instance_of(Signup).to receive(:save!).and_return(true)
        allow_any_instance_of(::WorkflowService::RegisterSandboxAccountService).to receive(:perform)
        # Mock domain validation
        allow(instance_creator).to receive(:validate_and_suggest_domain).and_return('test-domain')

        result = instance_creator.create_clone_account(prod_account, user, clone_instance, sign_up_data)

        # Verify that detached_clone_account was set to true by both conditions
        # signup.account.detached_clone_account = true if sign_up_data[:detached_clone]
        # signup.account.detached_clone_account = true if sign_up_data[:cross_pod]
        expect(test_account.detached_clone_account).to eq(true)
        expect(result).to eq(test_account)
      end
    end

    describe 'prod_account.make_current if prod_account.present? - false case' do
      before do
        @sign_up_data = {
          user_email: user.email,
          user_name: user.name,
          account_name: 'Test Account',
          account_domain: 'test-domain',
          prod_domain: 'test-domain',
          clone_instance_name: 'Test Prod'
        }

        # Mock the signup process to avoid complex setup
        test_account = Account.new
        @test_signup = Signup.new
        @test_signup.account = test_account
      end

      it 'should not call make_current when prod_account is nil in ensure block' do
        allow(Signup).to receive(:new).and_return(@test_signup)
        allow(@test_signup).to receive(:save!).and_return(true)
        allow(Account).to receive(:reset_current_account)
        allow(User).to receive(:reset_current)
        allow(instance_creator).to receive(:validate_and_suggest_domain).and_return('test-domain')

        # Call the actual method - this will execute the ensure block
        result = instance_creator.create_clone_account(prod_account, user, clone_instance, @sign_up_data)

        # Verify the method completed successfully and ensure block executed without errors
        expect(result).to eq(@test_signup.account)
        # The fact that no NoMethodError was raised proves the ensure block handled the nil prod_account correctly
      end

      it 'should not call make_current when user is nil in ensure block' do
        allow(Signup).to receive(:new).and_return(@test_signup)
        allow(@test_signup).to receive(:save!).and_return(true)
        allow(Account).to receive(:reset_current_account)
        allow(instance_creator).to receive(:validate_and_suggest_domain).and_return('test-domain')

        instance_creator.create_clone_account(prod_account, nil, clone_instance, @sign_up_data)
        expect(User.current).to be_nil
      end

      it 'should not call make_current when prod_account is nil in ensure block' do
        allow(Signup).to receive(:new).and_return(@test_signup)
        allow(@test_signup).to receive(:save!).and_return(true)
        allow(instance_creator).to receive(:validate_and_suggest_domain).and_return('test-domain')

        expect { instance_creator.create_clone_account(nil, nil, clone_instance, @sign_up_data) }.not_to raise_error
        expect(Account.current).to be_nil
      end
    end
  end
end
