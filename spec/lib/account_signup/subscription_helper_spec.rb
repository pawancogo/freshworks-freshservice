# frozen_string_literal: true
RSpec.describe AccountSignup::SubscriptionHelper do

  let(:cloud_type_params) { { name: 'ESM', template_type_id: 1 } }
  let(:object) { AccountSignup::Executor.new(params: { cloud_type: cloud_type_params }).extend(described_class) }
  describe "#perform_subscription_actions" do
    it 'should execute subscription actions' do
      expect(object).to receive(:set_cloud_type_and_plan)
      expect(object).to receive(:populate_skipped_fixtures)
      expect(object).to receive(:perform_feature_actions)
      object.perform_subscription_actions
    end

    it 'should assign cloud type and save' do
      expect(object).to receive(:assign_cloud_type_and_save)
      object.send(:set_cloud_type_and_plan)
    end

    it 'should set cloud type to subscription' do
      object.send(:set_cloud_type_and_plan)
      expect(object.subscription.reload.cloud_type).to eq(cloud_type_params.select { |k, _v| k == :name }.stringify_keys)
    end

    it 'should set plan name to subscription' do
      object.send(:set_cloud_type_and_plan)
      expect(object.subscription.plan_name).to eq('BusinessTeamPro')
    end

    it 'should save the subscription' do
      expect(object.subscription).to receive(:save!)
      object.send(:assign_cloud_type_and_save)
    end

    it 'should seed in populate skipped fixtures' do
      expect(SeedFu::PopulateSeed).to receive(:populate)
      object.send(:populate_skipped_fixtures)
    end

    it 'should not seed if Signup::SKIPPED_FIXTURES_ESM_SIGNUP is empty' do
      stub_const('::Signup::SKIPPED_FIXTURES_ESM_SIGNUP', [])
      expect(SeedFu::PopulateSeed).not_to receive(:populate)
      object.send(:populate_skipped_fixtures)
    end

    it 'should return plan name Essentials if esm_cloud_type?' do
      expect(object).to receive(:esm_cloud_type?).and_return(true)
      expect(object.send(:plan_id)).to eq(17)
    end

    it 'should return plan name Enterprise if not esm_cloud_type?' do
      expect(object).to receive(:esm_cloud_type?).and_return(false)
      expect(object.send(:plan_id)).to eq(14)
    end
  end
end
