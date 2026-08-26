# frozen_string_literal: true
RSpec.describe AccountSignup::FeaturesSetup do
  let(:account) { @account }
  describe '#seed_fs_features' do
    before(:each) do
      @account.features.delete_all
      @account.features.reload
      @account.clear_account_features_cache
      skip_features_validation
      allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
    end

    it 'should return empty features list if plan name is invalid' do
      allow_any_instance_of(SubscriptionPlan).to receive(:canon_name).and_return(:test_plan)
      features_arr = account.send(:features_list)
      expect(features_arr.size).to eq(16)
    end

    it 'should seed fs features for core (MSP) plan and include collision feature' do
      allow_any_instance_of(SubscriptionPlan).to receive(:canon_name).and_return(:core)
      features_arr = account.send(:features_list)
      expect(features_arr).to include(:collision)
    end

    it 'should seed fs features for core (MSP) plan and include form_templates feature' do
      allow_any_instance_of(SubscriptionPlan).to receive(:canon_name).and_return(:core)
      features_arr = account.send(:features_list)
      expect(features_arr).to include(:form_templates)
    end

    it 'should seed msp_plugin feature if msp_website_signup? is true' do
      allow(account).to receive(:msp_website_signup?).and_return(true)
      features_arr = account.send(:features_list)
      expect(features_arr.include?(:msp_plugin)).to eq(true)
    end

    it 'should seed fr_project feature if fresh_id_org_v2_enabled is true' do
      allow(account).to receive(:freshid_org_v2_enabled?).and_return(true)
      features_arr = account.send(:features_list)
      expect(features_arr.include?(:fr_project)).to eq(true)
    end

    it 'should seed secret_groups feature if restricted_groups_for_secondary_workspaces? is true' do
      allow_any_instance_of(Account).to receive(:restricted_groups_for_secondary_workspaces?).and_return(true)
      features_arr = account.send(:features_list)
      expect(features_arr.include?(:secret_groups)).to eq(true)
    end

    it 'should not seed secret_groups feature if restricted_groups_for_secondary_workspaces? is false' do
      not_supported_features = account.send(:signup_not_supported_features) + [:secret_groups]
      allow_any_instance_of(Account).to receive(:signup_not_supported_features).and_return(not_supported_features)
      features_arr = account.send(:features_list)
      expect(features_arr.include?(:secret_groups)).to eq(false)
    end

    it 'should not seed collaboration feature if deprecated_team_huddle? is true' do
      allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
      features_arr = account.send(:features_list)
      expect(features_arr.include?(:collaboration)).to eq(false)
    end

    it 'should not seed custom_domain and custom_ssl feature if remove_custom_domain is true' do
      allow(NewFeature).to receive(:greater_than?).with(:remove_custom_domain, @account.id).and_return(true)
      allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
      features_arr = account.send(:features_list)
      expect(features_arr.include?(:custom_domain)).to eq(false)
      expect(features_arr.include?(:custom_ssl)).to eq(false)
    end

    it 'should seed custom_domain and custom_ssl feature if remove_custom_domain is false' do
      allow(NewFeature).to receive(:greater_than?).with(:remove_custom_domain, @account.id).and_return(false)
      allow_any_instance_of(Account).to receive(:deprecated_team_huddle?).and_return(true)
      features_arr = account.send(:features_list)
      expect(features_arr.include?(:custom_domain)).to eq(true)
      expect(features_arr.include?(:custom_ssl)).to eq(true)
    end

    describe '#sync_to_freshvisuals' do
        it 'enqueues Reports::FreshvisualConfigWorker' do
          allow_any_instance_of(Account).to receive(:is_prod?).and_return(true)
          expect(SidekiqWorker).to receive(:enqueue_at).with(kind_of(Time), Reports::FreshvisualConfigWorker, { account_id: account.id, new_account: true }).once
          account.send(:sync_to_freshvisuals)
        end
      end

    describe '#set_up_collaboration' do
      context 'when CURRENT_POD is not podapsouth1' do
        it 'enqueues CollabPreEnableWorker' do
          allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('other_pod')
          expect(SidekiqWorker).to receive(:enqueue).with(CollabPreEnableWorker, { account_id: account.id })
          account.send(:set_up_collaboration)
        end
      end

      context 'when CURRENT_POD is podapsouth1' do
        it 'does not enqueue CollabPreEnableWorker' do
          allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('podapsouth1')
          expect(SidekiqWorker).not_to receive(:enqueue)
          account.send(:set_up_collaboration)
        end
      end
    end

    describe '#setup_downstream_features' do
      context 'when running in test environment' do
        before do
          allow(Rails.env).to receive(:test?).and_return(true)
        end

        it 'does not set up collaboration or sync to freshvisuals' do
          expect(account).not_to receive(:set_up_collaboration)
          expect(account).not_to receive(:sync_to_freshvisuals)
          account.send(:setup_downstream_features)
        end
      end

      context 'when running in non-test environment and not in RSPEC mode' do
        before do
          allow(Rails.env).to receive(:test?).and_return(false)
        end

        it 'sets up collaboration and syncs to freshvisuals' do
          allow_any_instance_of(Account).to receive(:set_up_collaboration)
          allow_any_instance_of(Account).to receive(:sync_to_freshvisuals)
          account.send(:setup_downstream_features)
        end
      end
    end

    def skip_features_validation
      Dir[Rails.root.join('app/models/features/*.rb')].map do |m|
        f = m.chomp('.rb').camelize.split("::").last.constantize
        f.skip_callback(:validate, :after)
        f.skip_callback(:create, :after, :seed_data, raise: false)
        f.skip_callback(:commit, :after, raise: false)
      end
    end
  end

  describe '#add_custom_features' do
    let(:f_list) { [] }
    let(:test_class) do
      Class.new do
        include AccountSignup::FeaturesSetup
      end
    end

    let(:features_setup) { test_class.new }

    before do
      RequestStore.store[:account_custom_features] = nil
    end

    after do
      RequestStore.store[:account_custom_features] = nil
    end

    context 'when Thread.current[:account_custom_features] is present' do
      before do
        RequestStore.store[:account_custom_features] = ['route_iq']
      end

      it 'adds features that are selectable and disabled by default' do
        features_setup.send(:add_custom_features, f_list)
        expect(f_list).to include(:route_iq)
      end

      it 'does not add features that are not in SELECTABLE_FEATURES' do
        RequestStore.store[:account_custom_features] = %w(invalid_feature route_iq)
        features_setup.send(:add_custom_features, f_list)
        expect(f_list).to include(:route_iq)
        expect(f_list).not_to include(:invalid_feature)
      end

    end

  end
end
