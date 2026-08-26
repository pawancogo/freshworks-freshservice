# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ::ConfigConcerns::Callbacks, type: :concern do
  include ConfigHelper
  let(:configs) do
    Class.new(ApplicationRecord) do
      include ::ConfigConcerns::Callbacks
      self.table_name = 'configs'
    end
  end
  let(:config_instance) { configs.new }
  before do
    config_instance.account_id = @account.id
    config_instance.config = { freddy_insights: true }
    config_instance.config_type = Config::TYPES[:freddy]
    allow(config_instance).to receive_messages(
      # Methods that return boolean values
      workload_turned_off?: false,
      config_type_workload?: false,
      config_type_predictive_intelligence?: false
    )
    allow(config_instance).to receive(:method_missing)
  end

  describe '#freddy_insights_callbacks' do
    before do
      allow(Account).to receive(:current).and_return(@account)
      allow(config_instance).to receive(:freddy_insight_setting_updated?).and_return(false)
    end
    context 'when freddy_insight_setting_updated? is true' do
      before do
        allow(config_instance).to receive(:freddy_insight_setting_updated?).and_return(true)
      end
      it 'executes conditional callbacks' do
        expect(@account).to receive(:freddy_sync_bots).once
        expect(@account).to receive(:conv_analytics_feature_sync).once
        expect(@account).to receive(:configure_insights_privilege).once
        expect(config_instance).to receive(:send_freddy_insight_setting_metric).once
        onboarder_double = double('KbaseInsightsOnboarder')
        expect(Solution::KnowledgeCue::KbaseInsightsOnboarder).to receive(:new).with(freddy_config: config_instance).and_return(onboarder_double)
        expect(onboarder_double).to receive(:call).once
        config_instance.freddy_insights_callbacks
      end
    end

    context 'when freddy_insight_setting_updated? is false' do
      it 'skips conditional callbacks' do
        expect(@account).to receive(:freddy_sync_bots).once
        expect(@account).not_to receive(:conv_analytics_feature_sync)
        expect(@account).not_to receive(:configure_insights_privilege)
        expect(config_instance).to receive(:send_freddy_insight_setting_metric).once
        onboarder_double = double('KbaseInsightsOnboarder')
        expect(Solution::KnowledgeCue::KbaseInsightsOnboarder).to receive(:new).with(freddy_config: config_instance).and_return(onboarder_double)
        expect(onboarder_double).to receive(:call).once
        config_instance.freddy_insights_callbacks
      end
    end

    context 'when a callback raises an exception' do
      before do
        allow(Rails.logger).to receive(:error)
      end

      it 'logs the error and continues with other callbacks' do
        # Make the first callback fail
        expect(@account).to receive(:freddy_sync_bots).and_raise(StandardError.new('Test error'))
        # Expect other callbacks to still be called
        expect(config_instance).to receive(:send_freddy_insight_setting_metric).once
        onboarder_double = double('KbaseInsightsOnboarder')
        expect(Solution::KnowledgeCue::KbaseInsightsOnboarder).to receive(:new).with(freddy_config: config_instance).and_return(onboarder_double)
        expect(onboarder_double).to receive(:call).once
        config_instance.freddy_insights_callbacks
        # Each failed callback logs error message + backtrace (2 calls total)
        expect(Rails.logger).to have_received(:error).exactly(2).times
        expect(Rails.logger).to have_received(:error).with("Freddy Insights Callback 'freddy_sync_bots' failed: StandardError - Test error")
      end

      it 'handles multiple callback failures independently' do
        # Make multiple callbacks fail
        expect(@account).to receive(:freddy_sync_bots).and_raise(StandardError.new('First error'))
        expect(config_instance).to receive(:send_freddy_insight_setting_metric).and_raise(RuntimeError.new('Second error'))
        # This one should still be called
        onboarder_double = double('KbaseInsightsOnboarder')
        expect(Solution::KnowledgeCue::KbaseInsightsOnboarder).to receive(:new).with(freddy_config: config_instance).and_return(onboarder_double)
        expect(onboarder_double).to receive(:call).once
        config_instance.freddy_insights_callbacks
        # 2 failed callbacks = 4 total Rails.logger.error calls (2 per failure: message + backtrace)
        expect(Rails.logger).to have_received(:error).exactly(4).times
        expect(Rails.logger).to have_received(:error).with("Freddy Insights Callback 'freddy_sync_bots' failed: StandardError - First error")
        expect(Rails.logger).to have_received(:error).with("Freddy Insights Callback 'send_freddy_insight_setting_metric' failed: RuntimeError - Second error")
      end
    end
  end

  describe '#freddy_insights_toggled_on?' do
    context 'when freddy_insights changes from false to true' do
      before do
        allow(config_instance).to receive(:changes).and_return(
          'config' => [{ 'freddy_insights' => false }, { 'freddy_insights' => true }]
        )
      end

      it 'returns true' do
        expect(config_instance.send(:freddy_insights_toggled_on?)).to be_truthy
      end
    end

    context 'when freddy_insights changes from nil to true' do
      before do
        allow(config_instance).to receive(:changes).and_return(
          'config' => [{}, { 'freddy_insights' => true }]
        )
      end

      it 'returns true' do
        expect(config_instance.send(:freddy_insights_toggled_on?)).to be_truthy
      end
    end

    context 'when freddy_insights changes from true to false' do
      before do
        allow(config_instance).to receive(:changes).and_return(
          'config' => [{ 'freddy_insights' => true }, { 'freddy_insights' => false }]
        )
      end

      it 'returns false (only toggled on should update insights_enablement_time)' do
        expect(config_instance.send(:freddy_insights_toggled_on?)).to be_falsey
      end
    end

    context 'when freddy_insights is unchanged but other config keys change' do
      before do
        allow(config_instance).to receive(:changes).and_return(
          'config' => [{ 'freddy_insights' => true, 'ticket_summary' => false },
                       { 'freddy_insights' => true, 'ticket_summary' => true }]
        )
      end

      it 'returns false (insights_enablement_time should not be updated)' do
        expect(config_instance.send(:freddy_insights_toggled_on?)).to be_falsey
      end
    end

    context 'when freddy_insights remains true (no change)' do
      before do
        allow(config_instance).to receive(:changes).and_return(
          'config' => [{ 'freddy_insights' => true }, { 'freddy_insights' => true }]
        )
      end

      it 'returns false' do
        expect(config_instance.send(:freddy_insights_toggled_on?)).to be_falsey
      end
    end

    context 'when config change is blank' do
      before do
        allow(config_instance).to receive(:changes).and_return({})
      end

      it 'returns false' do
        expect(config_instance.send(:freddy_insights_toggled_on?)).to be_falsey
      end
    end

    context 'when config change has nil values' do
      before do
        allow(config_instance).to receive(:changes).and_return('config' => [nil, { 'freddy_insights' => true }])
      end

      it 'handles nil old config and returns true when toggled on' do
        expect(config_instance.send(:freddy_insights_toggled_on?)).to be_truthy
      end
    end
  end

  describe 'Dynamic feature callbacks' do
    let(:skill_config_instance) { configs.new }

    before do
      skill_config_instance.account_id = @account.id
      skill_config_instance.config_type = Config::TYPES[:skill]
      allow(Account).to receive(:current).and_return(@account)
    end

    describe '#dynamic_feature_callback?' do
      context 'when callback_config is nil' do
        before do
          allow(skill_config_instance).to receive(:valid_transaction_for_callback?).and_return(true)
          allow(skill_config_instance).to receive(:callback_config).and_return(nil)
        end

        it 'returns false' do
          expect(skill_config_instance.send(:dynamic_feature_callback?)).to be_falsey
        end
      end

      context 'when valid_transaction_for_callback? is false' do
        before do
          allow(skill_config_instance).to receive(:valid_transaction_for_callback?).and_return(false)
        end

        it 'returns false' do
          expect(skill_config_instance.send(:dynamic_feature_callback?)).to be_falsey
        end
      end

      context 'when callback_config exists and has no condition' do
        let(:callback_config) { { feature_name: :skill_based_routing } }

        before do
          allow(skill_config_instance).to receive(:valid_transaction_for_callback?).and_return(true)
          allow(skill_config_instance).to receive(:callback_config).and_return(callback_config)
        end

        it 'returns true when condition is nil' do
          expect(skill_config_instance.send(:dynamic_feature_callback?)).to be_truthy
        end
      end

      context 'when callback_config exists and has a condition' do
        let(:callback_config) { { feature_name: :skill_based_routing, condition: :skill_config_changed? } }

        before do
          allow(skill_config_instance).to receive(:valid_transaction_for_callback?).and_return(true)
          allow(skill_config_instance).to receive(:callback_config).and_return(callback_config)
        end

        it 'calls the condition method and returns its result' do
          expect(skill_config_instance).to receive(:skill_config_changed?).and_return(true)
          expect(skill_config_instance.send(:dynamic_feature_callback?)).to be_truthy
        end

        it 'returns false when condition method returns false' do
          expect(skill_config_instance).to receive(:skill_config_changed?).and_return(false)
          expect(skill_config_instance.send(:dynamic_feature_callback?)).to be_falsey
        end
      end
    end

    describe '#trigger_dynamic_feature_callbacks' do
      let(:feature_instance) { double('Feature') }
      let(:callback_config) { { feature_name: :skill_based_routing, callback_args: -> (config) { { enabled: config[:enabled] } } } }

      before do
        allow(skill_config_instance).to receive(:callback_config).and_return(callback_config)
        allow(skill_config_instance).to receive(:config).and_return({ enabled: true })
      end

      context 'when feature instance exists' do
        before do
          allow(skill_config_instance).to receive(:get_feature_instance).with(:skill_based_routing).and_return(feature_instance)
        end

        it 'calls push_feature_update_to_central with prepared args' do
          expect(skill_config_instance).to receive(:prepare_callback_args).with(callback_config).and_return({ enabled: true })
          expect(feature_instance).to receive(:push_feature_update_to_central).with({ enabled: true })
          skill_config_instance.send(:trigger_dynamic_feature_callbacks)
        end
      end

      context 'when feature instance is nil' do
        before do
          allow(skill_config_instance).to receive(:get_feature_instance).with(:skill_based_routing).and_return(nil)
        end

        it 'returns early without calling push_feature_update_to_central' do
          expect(skill_config_instance).not_to receive(:prepare_callback_args)
          skill_config_instance.send(:trigger_dynamic_feature_callbacks)
        end
      end

      context 'when an error occurs' do
        before do
          allow(skill_config_instance).to receive(:get_feature_instance).with(:skill_based_routing).and_return(feature_instance)
          allow(skill_config_instance).to receive(:prepare_callback_args).and_raise(StandardError.new('Test error'))
          allow(skill_config_instance).to receive(:config_type_symbol).and_return(:skill)
          allow(Rails.logger).to receive(:error)
        end

        it 'logs the error with account and config type information' do
          skill_config_instance.send(:trigger_dynamic_feature_callbacks)
          expect(Rails.logger).to have_received(:error).with("Dynamic feature callback failed for account - #{@account.id} - skill: StandardError - Test error")
        end
      end
    end

    describe '#skill_config_changed?' do
      context 'when enabled status changes from false to true' do
        before do
          allow(skill_config_instance).to receive(:previous_changes).and_return({
            'config' => [{ enabled: false }, { enabled: true }]
          })
        end

        it 'returns true' do
          expect(skill_config_instance.send(:skill_config_changed?)).to be_truthy
        end
      end

      context 'when enabled status changes from true to false' do
        before do
          allow(skill_config_instance).to receive(:previous_changes).and_return({
            'config' => [{ enabled: true }, { enabled: false }]
          })
        end

        it 'returns true' do
          expect(skill_config_instance.send(:skill_config_changed?)).to be_truthy
        end
      end

      context 'when enabled status remains the same' do
        before do
          allow(skill_config_instance).to receive(:previous_changes).and_return({
            'config' => [{ enabled: true }, { enabled: true }]
          })
        end

        it 'returns false' do
          expect(skill_config_instance.send(:skill_config_changed?)).to be_falsey
        end
      end

      context 'when config is nil' do
        before do
          allow(skill_config_instance).to receive(:previous_changes).and_return({
            'config' => [nil, { enabled: true }]
          })
        end

        it 'handles nil config gracefully' do
          expect(skill_config_instance.send(:skill_config_changed?)).to be_truthy
        end
      end
    end

    describe '#get_feature_instance' do
      let(:features_mock) { double('Features') }

      before do
        allow(@account).to receive(:features).and_return(features_mock)
      end

      context 'when account has the feature included' do
        before do
          allow(@account).to receive(:features_included?).with(:skill_based_routing).and_return(true)
        end

        it 'returns the feature instance' do
          feature_instance = double('FeatureInstance')
          expect(features_mock).to receive(:skill_based_routing).and_return(feature_instance)
          result = skill_config_instance.send(:get_feature_instance, :skill_based_routing)
          expect(result).to eq(feature_instance)
        end
      end

      context 'when account does not have the feature included' do
        before do
          allow(@account).to receive(:features_included?).with(:skill_based_routing).and_return(false)
        end

        it 'returns nil' do
          result = skill_config_instance.send(:get_feature_instance, :skill_based_routing)
          expect(result).to be_nil
        end
      end
    end

    describe '#prepare_callback_args' do
      context 'when callback_config has callback_args' do
        let(:callback_config) do
          {
            callback_args: -> (config) { { enabled: config[:enabled], custom: 'value' } }
          }
        end

        before do
          allow(skill_config_instance).to receive(:config).and_return({ enabled: true, other: 'data' })
        end

        it 'calls the callback_args lambda with current config data' do
          result = skill_config_instance.send(:prepare_callback_args, callback_config)
          expect(result).to eq({ enabled: true, custom: 'value' })
        end
      end

      context 'when using CONFIG_TO_FEATURE_MAPPING callback_args' do
        let(:skill_mapping) { ::ConfigConcerns::Callbacks::CONFIG_TO_FEATURE_MAPPING[:skill] }

        before do
          allow(skill_config_instance).to receive(:config).and_return({ enabled: true })
        end

        it 'uses the lambda from CONFIG_TO_FEATURE_MAPPING correctly' do
          result = skill_config_instance.send(:prepare_callback_args, skill_mapping)
          expect(result).to eq({ enabled: true })
        end
      end

      context 'when callback_config has no callback_args' do
        let(:callback_config) { { feature_name: :skill_based_routing } }

        it 'returns empty hash' do
          result = skill_config_instance.send(:prepare_callback_args, callback_config)
          expect(result).to eq({})
        end
      end

      context 'when config is nil' do
        let(:callback_config) do
          {
            callback_args: -> (config) { { enabled: config[:enabled] } }
          }
        end

        before do
          allow(skill_config_instance).to receive(:config).and_return(nil)
        end

        it 'handles nil config gracefully' do
          result = skill_config_instance.send(:prepare_callback_args, callback_config)
          expect(result).to eq({ enabled: nil })
        end
      end
    end

    describe 'private methods' do
      describe '#valid_transaction_for_callback?' do
        before do
          allow(skill_config_instance).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
          allow(skill_config_instance).to receive(:config_previously_changed?).and_return(true)
          allow(skill_config_instance).to receive(:config_type_symbol).and_return(:skill)
        end

        it 'returns true when all conditions are met' do
          result = skill_config_instance.send(:valid_transaction_for_callback?)
          expect(result).to be_truthy
        end

        it 'returns false when transaction does not include update action' do
          allow(skill_config_instance).to receive(:transaction_include_any_action?).with([:update]).and_return(false)
          result = skill_config_instance.send(:valid_transaction_for_callback?)
          expect(result).to be_falsey
        end

        it 'returns false when config was not previously changed' do
          allow(skill_config_instance).to receive(:config_previously_changed?).and_return(false)
          result = skill_config_instance.send(:valid_transaction_for_callback?)
          expect(result).to be_falsey
        end

        it 'returns false when config_type_symbol is not present' do
          allow(skill_config_instance).to receive(:config_type_symbol).and_return(nil)
          result = skill_config_instance.send(:valid_transaction_for_callback?)
          expect(result).to be_falsey
        end
      end

      describe '#config_type_symbol' do
        before do
          allow(Config::TYPES).to receive(:key).with(skill_config_instance.config_type).and_return(:skill)
        end

        it 'returns the config type symbol' do
          result = skill_config_instance.send(:config_type_symbol)
          expect(result).to eq(:skill)
        end

        it 'memoizes the result' do
          skill_config_instance.send(:config_type_symbol)
          result = skill_config_instance.send(:config_type_symbol)
          expect(Config::TYPES).to have_received(:key).once
          expect(result).to eq(:skill)
        end
      end

      describe '#callback_config' do
        before do
          allow(skill_config_instance).to receive(:config_type_symbol).and_return(:skill)
        end

        it 'returns the callback config for the config type' do
          result = skill_config_instance.send(:callback_config)
          expect(result).to eq(::ConfigConcerns::Callbacks::CONFIG_TO_FEATURE_MAPPING[:skill])
        end

        it 'memoizes the result' do
          skill_config_instance.send(:callback_config)
          result = skill_config_instance.send(:callback_config)
          expect(result).to eq(::ConfigConcerns::Callbacks::CONFIG_TO_FEATURE_MAPPING[:skill])
        end

        it 'returns nil when config type is not in mapping' do
          allow(skill_config_instance).to receive(:config_type_symbol).and_return(:unknown)
          result = skill_config_instance.send(:callback_config)
          expect(result).to be_nil
        end
      end
    end
  end

  describe 'Skill-based routing callbacks' do
    let(:skill_config_instance) { configs.new }

    before do
      skill_config_instance.account_id = @account.id
      skill_config_instance.config_type = Config::TYPES[:skill]
      allow(Account).to receive(:current).and_return(@account)
      allow(SidekiqWorker).to receive(:enqueue)
    end

    describe '#handle_assignment_policy_activation' do
      context 'when skill computation is completed' do
        it 'activates assignment policies' do
          allow(skill_config_instance).to receive(:parse_config_changes).and_return([
            { is_computation_done: false, enabled: true },
            { is_computation_done: true, enabled: true }
          ])
          expect(SidekiqWorker).to receive(:enqueue).with(
            IntelligentAssignment::PolicyActivationWorker,
            { active: true }
          )
          skill_config_instance.handle_assignment_policy_activation
        end
      end

      context 'when skill is toggled off' do
        it 'deactivates assignment policies' do
          allow(skill_config_instance).to receive(:parse_config_changes).and_return([
            { enabled: true },
            { enabled: false }
          ])
          expect(SidekiqWorker).to receive(:enqueue).with(
            IntelligentAssignment::PolicyActivationWorker,
            { active: false }
          )
          skill_config_instance.handle_assignment_policy_activation
        end
      end

      context 'when skill remains disabled' do
        it 'does not enqueue any worker' do
          allow(skill_config_instance).to receive(:parse_config_changes).and_return([
            { enabled: false },
            { enabled: false }
          ])
          expect(SidekiqWorker).not_to receive(:enqueue)
          skill_config_instance.handle_assignment_policy_activation
        end
      end
    end
  end

  describe '#send_skill_routing_email_notifications' do
    let(:skill_config_instance) { configs.new }

    before do
      skill_config_instance.account_id = @account.id
      skill_config_instance.config_type = Config::TYPES[:skill]
      allow(Account).to receive(:current).and_return(@account)
    end

    context 'when transaction does not include update action' do
      before do
        allow(skill_config_instance).to receive(:transaction_include_any_action?).with([:update]).and_return(false)
      end

      it 'returns early without calling helper' do
        expect(SkillCore::ConfigHelper).not_to receive(:send_email_notifications_to_admins)
        skill_config_instance.send_skill_routing_email_notifications
      end
    end

    context 'when transaction includes update action' do
      let(:previous_changes) { { 'config' => [{ enabled: false }, { enabled: true }] } }

      before do
        allow(skill_config_instance).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
        allow(skill_config_instance).to receive(:previous_changes).and_return(previous_changes)
      end

      it 'calls SkillCore::ConfigHelper.send_email_notifications_to_admins with previous_changes' do
        expect(SkillCore::ConfigHelper).to receive(:send_email_notifications_to_admins).with(previous_changes)
        skill_config_instance.send_skill_routing_email_notifications
      end
    end
  end

  describe '#schedule_computation_delay_check' do
    let(:skill_config_instance) { configs.new }

    before do
      skill_config_instance.account_id = @account.id
      skill_config_instance.config_type = Config::TYPES[:skill]
      allow(Account).to receive(:current).and_return(@account)
    end

    context 'when transaction does not include update action' do
      before do
        allow(skill_config_instance).to receive(:transaction_include_any_action?).with([:update]).and_return(false)
      end

      it 'returns early without calling helper' do
        expect(SkillCore::ConfigHelper).not_to receive(:schedule_computation_delay_notification)
        skill_config_instance.schedule_computation_delay_check
      end
    end

    context 'when transaction includes update action' do
      let(:previous_changes) { { 'config' => [{ is_migration_done: false }, { is_migration_done: true }] } }

      before do
        allow(skill_config_instance).to receive(:transaction_include_any_action?).with([:update]).and_return(true)
        allow(skill_config_instance).to receive(:previous_changes).and_return(previous_changes)
      end

      it 'calls SkillCore::ConfigHelper.schedule_computation_delay_notification with previous_changes' do
        expect(SkillCore::ConfigHelper).to receive(:schedule_computation_delay_notification).with(previous_changes)
        skill_config_instance.schedule_computation_delay_check
      end
    end
  end
end
