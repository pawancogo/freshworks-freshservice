# frozen_string_literal: true
require 'spec_helper'

RSpec.describe InstanceManagement::Modules::AccountAdditionalConfiguration do
  let(:account_instance) { double(Account, exported_flags: %w[feature_a feature_b]) }
  let(:configurator) { described_class.new }
  before do
    allow(Account).to receive(:current).and_return(account_instance)
    allow(account_instance).to receive(:flag_dependency_met?).with(anything).and_return(false)
    allow(configurator).to receive(:flag_present?).with("feature_y").and_return(true)
    InstanceManagement::Modules::AccountAdditionalConfiguration.class_eval do
      public :create_flag
    end
    stub_const("InstanceManagement::Modules::AccountAdditionalConfiguration::FLAG_DEPENDENCIES", {
      "feature_y" => { "required_flags" => [] }
    })
  end

  describe '#create_dependent_features' do
    let(:feature_class) { class_double('Features::SomeFeature', required_features: [String, Integer]) }

    subject(:importer) { described_class.new }

    before do
      allow(Features::Feature).to receive(:sym_to_class).with(:some_feature).and_return(feature_class)
      allow(Features::Feature).to receive(:class_to_sym).with(String).and_return(:string_feature)
      allow(Features::Feature).to receive(:class_to_sym).with(Integer).and_return(:integer_feature)

      allow(importer).to receive(:create_feature)
    end

    it 'calls create_feature for each required feature' do
      importer.send("create_dependent_features", :some_feature)

      expect(importer).to have_received(:create_feature).with(:string_feature)
      expect(importer).to have_received(:create_feature).with(:integer_feature)
    end
  end

  describe '#set_redis_keys' do
    let(:account) { instance_double(Account, id: 42) }
    let(:redis_key_values) do
      {
        'AGENT_LIMIT_KEY' => '100',
        'BLANK_KEY' => '',
        'NIL_KEY' => nil
      }
    end

    subject(:importer) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)

      allow(Itil::RedisKeys).to receive(:const_get).with('AGENT_LIMIT_KEY')
        .and_return('agent_limit_key:%{account_id}')
      allow(Itil::RedisKeys).to receive(:const_get).with('BLANK_KEY')
        .and_return('blank_key:%{account_id}')
      allow(Itil::RedisKeys).to receive(:const_get).with('NIL_KEY')
        .and_return('nil_key:%{account_id}')

      allow(BaseRedis).to receive(:set_key)
    end

    it 'sets redis keys with non-blank values' do
      importer.send("set_redis_keys", redis_key_values)

      expect(BaseRedis).to have_received(:set_key).with('agent_limit_key:42', '100')
      expect(BaseRedis).not_to have_received(:set_key).with('blank_key:42', anything)
      expect(BaseRedis).not_to have_received(:set_key).with('nil_key:42', anything)
    end
  end

  describe '#create_addon_mapping' do
    let(:account) { instance_double(Account, id: 42) }
    let(:addon_mapping_scope) { double('AddonMappingScope') }
    let(:addon_mapping) { double('AddonMappingInstance') }

    let(:addon_hash) do
      [
        { subscription_addon_id: 1, quantity: 10 },
        { subscription_addon_id: 2, quantity: 20 }
      ]
    end

    let(:expected_quantity_hash) do
      {
        '1' => 10,
        '2' => 20
      }
    end

    subject(:importer) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(Subscription::AddonMapping).to receive(:where)
        .with(account_id: 42)
        .and_return(addon_mapping_scope)

      allow(addon_mapping_scope).to receive(:new).and_return(addon_mapping)
      allow(addon_mapping).to receive(:im_reverse_sync)
    end

    it 'calls im_reverse_sync with correct quantity_hash' do
      importer.send("create_addon_mapping", addon_hash)

      expect(addon_mapping).to have_received(:im_reverse_sync).with(
        :save,
        %w[1 2],
        {
          'quantity_hash' => expected_quantity_hash,
          'bulk_operation' => true
        }
      )
    end

    it 'returns early if addon_hash is blank' do
      expect(importer.send("create_addon_mapping", nil)).to be_nil
      expect(importer.send("create_addon_mapping", [])).to be_nil
    end
  end

  describe '#import' do
    let(:account) { instance_double(Account) }
    let(:subscription) { double('Subscription') }
    let(:features) { double('Features', sandbox_display: sandbox_display) }
    let(:sandbox_display) { double('SandboxDisplay') }

    let(:model_hash) do
      {
        flags: [{ name: 'flag1' }],
        features: ['feature1'],
        addons: ['addon1'],
        agent_limit: 5,
        configs: ['config1'],
        redis_keys: ['key1']
      }
    end

    let(:importer) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:subscription).and_return(subscription)
      allow(account).to receive(:features).and_return(features)
      allow(account).to receive(:features_included?).with(:sandbox).and_return(false)
      allow(account).to receive(:itam_powered_from_device42?).and_return(false)

      allow(subscription).to receive(:safe_send)

      allow(importer).to receive(:create_flag)
      allow(importer).to receive(:create_feature)
      allow(importer).to receive(:create_addon_mapping)
      allow(importer).to receive(:create_configs)
      allow(importer).to receive(:set_redis_keys)
      allow(importer).to receive(:import_result)
      allow(sandbox_display).to receive(:destroy)
    end

    it 'imports data and calls all expected methods' do
      importer.import(nil, 'api_name', model_hash)

      expect(importer).to have_received(:create_flag).with(name: 'flag1')
      expect(importer).to have_received(:create_feature).with('feature1')
      expect(importer).to have_received(:create_addon_mapping).with(['addon1'])
      expect(subscription).to have_received(:safe_send).with(:import_agent_limit, nil, nil, { 'agent_limit' => 5 })
      expect(importer).to have_received(:create_configs).with(['config1'])
      expect(importer).to have_received(:set_redis_keys).with(['key1'])
      expect(sandbox_display).to have_received(:destroy)
      expect(importer).to have_received(:import_result).with(:completed, account)
    end
  end

  describe '#create_flag' do
    context 'when flag dependencies are not met' do
      it 'enables required flags first before enabling the requested flag and return true' do
        expect(configurator).to receive(:create_flag).with('feature_y').ordered.and_call_original
        expect(account_instance).to receive(:safe_send).with("enable_feature_y!")
        configurator.create_flag("feature_y")
      end
    end

    context "when flag is NOT present" do
      it "does not enable the flag and skips if condition (return false)" do
        allow(configurator).to receive(:flag_present?).with("feature_y").and_return(false)
        expect(account_instance).not_to receive(:safe_send)
        configurator.create_flag("feature_y")
      end
    end

    context 'when flag is parallel_approvals, enqueue ApprovalsService::ApprovalFlagSyncWorker' do
      it 'enables required flags first before enabling the requested flag and return true' do
        stub_const('InstanceManagement::Modules::AccountAdditionalConfiguration::FLAG_DEPENDENCIES', {
          'parallel_approvals' => { 'required_flags' => [] }
        })
        allow(account_instance).to receive(:flag_dependency_met?).with(anything).and_return(true)
        allow(configurator).to receive(:flag_present?).with('parallel_approvals').and_return(true)
        expect(account_instance).to receive(:safe_send).with("enable_parallel_approvals!")
        expect(SidekiqWorker).to receive(:enqueue).with(ApprovalsService::ApprovalFlagSyncWorker, {})
        configurator.create_flag('parallel_approvals')
      end
    end

    context 'when flag is parallel_approvals and dependencies are not met, enqueue ApprovalsService::ApprovalFlagSyncWorker' do
      it 'enables required flags first before enabling the requested flag and return true' do
        stub_const('InstanceManagement::Modules::AccountAdditionalConfiguration::FLAG_DEPENDENCIES', {
          'parallel_approvals' => { 'required_flags' => [] }
        })
        allow(account_instance).to receive(:flag_dependency_met?).with(anything).and_return(false)
        allow(configurator).to receive(:flag_present?).with('parallel_approvals').and_return(true)
        expect(account_instance).to receive(:safe_send).with("enable_parallel_approvals!")
        expect(SidekiqWorker).to receive(:enqueue).with(ApprovalsService::ApprovalFlagSyncWorker, {})
        configurator.create_flag('parallel_approvals')
      end
    end
  end

  describe '#import - itam_powered_from_device42 PO & contract features' do
    let(:account) { instance_double(Account) }
    let(:subscription) { double('Subscription') }
    let(:features) { double('Features', sandbox_display: double(destroy: true)) }
    let(:importer) { described_class.new }

    let(:model_hash) do
      { flags: [], features: ['feature1'], addons: nil, agent_limit: nil, configs: nil, redis_keys: nil }
    end

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:subscription).and_return(subscription)
      allow(account).to receive(:features).and_return(features)
      allow(account).to receive(:features_included?).with(:sandbox).and_return(false)
      allow(importer).to receive(:create_feature)
      allow(importer).to receive(:import_result)
    end

    context 'when account is itam_powered_from_device42' do
      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(true)
      end

      it 'creates purchase_order and contract features' do
        importer.import(nil, 'api_name', model_hash)

        expect(importer).to have_received(:create_feature).with(:purchase_order)
        expect(importer).to have_received(:create_feature).with(:contract)
      end
    end

    context 'when account is not itam_powered_from_device42' do
      before do
        allow(account).to receive(:itam_powered_from_device42?).and_return(false)
      end

      it 'does not create purchase_order or contract features' do
        importer.import(nil, 'api_name', model_hash)

        expect(importer).not_to have_received(:create_feature).with(:purchase_order)
        expect(importer).not_to have_received(:create_feature).with(:contract)
      end
    end
  end

  describe '#create_configs' do
    let(:account) { double('Account') }
    let(:configs_relation) { double('ConfigsRelation') }
    let(:config_rule) { double('ConfigRule') }
    let(:instance) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:configs).and_return(configs_relation)
      allow(config_rule).to receive(:assign_attributes)
      allow(config_rule).to receive(:save!)
    end

    it 'finds or initializes, assigns attributes, and saves each config' do
      configs = [
        { config_type: 'type1', value: 'foo' },
        { config_type: 'type2', value: 'bar' }
      ]
      expect(configs_relation).to receive(:find_or_initialize_by).with({config_type: 'type1'}).and_return(config_rule)
      expect(config_rule).to receive(:assign_attributes).with(configs[0])
      expect(config_rule).to receive(:save!)
      expect(configs_relation).to receive(:find_or_initialize_by).with({config_type: 'type2'}).and_return(config_rule)
      expect(config_rule).to receive(:assign_attributes).with(configs[1])
      expect(config_rule).to receive(:save!)
      instance.send("create_configs", configs)
    end
  end

  describe '#flag_present?' do
    let(:account) { double('Account') }
    let(:instance) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
    end

    it 'returns true if account responds to enable_flag! and flag is not enabled' do
      allow(account).to receive(:respond_to?).with('enable_testflag!').and_return(true)
      allow(account).to receive(:safe_send).with('testflag?').and_return(false)
      expect(instance.send("flag_present?", 'testflag')).to be true
    end

    it 'returns false if account does not respond to enable_flag!' do
      allow(account).to receive(:respond_to?).with('enable_testflag!').and_return(false)
      expect(instance.send("flag_present?", 'testflag')).to be false
    end

    it 'returns false if flag is already enabled' do
      allow(account).to receive(:respond_to?).with('enable_testflag!').and_return(true)
      allow(account).to receive(:safe_send).with('testflag?').and_return(true)
      expect(instance.send("flag_present?", 'testflag')).to be false
    end
  end

  describe '#feature_present?' do
    let(:account) { double('Account') }
    let(:features) { double('Features') }
    let(:instance) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:features).and_return(features)
    end

    it 'returns true if features responds to feature and feature is not enabled' do
      allow(features).to receive(:respond_to?).with('some_feature').and_return(true)
      allow(features).to receive(:safe_send).with('some_feature?').and_return(false)
      expect(instance.send("feature_present?", 'some_feature')).to be true
    end

    it 'returns false if features does not respond to feature' do
      allow(features).to receive(:respond_to?).with('some_feature').and_return(false)
      expect(instance.send("feature_present?", 'some_feature')).to be false
    end

    it 'returns false if feature is already enabled' do
      allow(features).to receive(:respond_to?).with('some_feature').and_return(true)
      allow(features).to receive(:safe_send).with('some_feature?').and_return(true)
      expect(instance.send("feature_present?", 'some_feature')).to be false
    end
  end

  describe '#create_feature' do
    let(:account) { double('Account') }
    let(:features) { double('Features') }
    let(:feature_obj) { double('FeatureObj') }
    let(:instance) { described_class.new }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:features).and_return(features)
      allow(instance).to receive(:feature_present?).with(:some_feature).and_return(true)
      allow(features).to receive(:public_send).with(:some_feature).and_return(feature_obj)
    end

    it 'calls create on the feature if present' do
      expect(feature_obj).to receive(:create)
      instance.send("create_feature", :some_feature)
    end

    it 'calls create_dependent_features if Features::RequirementsError is raised' do
      allow(feature_obj).to receive(:create).and_raise(Features::RequirementsError)
      expect(instance).to receive(:create_dependent_features).with(:some_feature)
      instance.send("create_feature", :some_feature)
    end

    it 'logs and sets import_status to :partially_completed on generic error' do
      allow(feature_obj).to receive(:create).and_raise(StandardError.new("boom"))
      expect(Rails.logger).to receive(:info).with(/Error while creating feature in account additional import/)
      expect(instance).to receive(:import_status=).with(:partially_completed)
      instance.send("create_feature", :some_feature)
    end

    it 'does nothing if feature_present? is false' do
      allow(instance).to receive(:feature_present?).with(:some_feature).and_return(false)
      expect(features).not_to receive(:public_send)
      instance.send("create_feature", :some_feature)
    end
  end
end
