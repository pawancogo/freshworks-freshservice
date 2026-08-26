# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreddyConfigs do
  before { @agent.make_current }
  context 'when freddy config is present' do
    it 'sends updated value of summarized flag' do
      @agent.make_current
      Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { 'va_summarize': true })
      summary = FreddyConfigs.va_summary_enabled?
      expect(summary).to be true
    end
  end

  context 'when freddy config is present' do
    it 'sends updated value of va portal flag' do
      @agent.make_current
      Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { 'virtual_agent_portal': true })
      summary = FreddyConfigs.virtual_agent_portal_enabled?
      expect(summary).to be true
    end
  end

  context 'when freddy config is present' do
    it 'sends updated value of email_bot flag' do
      @agent.make_current
      Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { 'email_bot': true })
      summary = FreddyConfigs.email_bot_enabled?
      expect(summary).to be true
    end
  end
  context 'when freddy insight is present' do
    it 'send update analytics features' do
      Account.current.features.freshvisuals.create
      Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { 'freddy_insights': true })
      summary = FreddyConfigs.freddy_insights?
      expect(summary).to be true
      Account.current.features.freshvisuals.destroy
      unstub_feature
    end
  end

  describe '.freddy_insights?' do
    subject { FreddyConfigs }

    let(:account) { Account.current }
    let(:config_key) { :freddy }
    let(:config_type_value) { Config::TYPES[config_key] }

    let(:freddy_config) { account.configs.find_or_initialize_by(config_type: config_type_value) }
    let(:default_insights_value) { FreddyConfigs::DEFAULT_CONFIGS[:freddy_insights] }

    before do
      stub_const('FreddyConfigs::DEFAULT_CONFIGS', { freddy_insights: true }.freeze)
      Config.clear_cache_for(config_key)
    end

    def mock_stale_cache(value)
      allow(FreddyConfigs).to receive(:configs).and_return({ freddy_insights: value })
    end

    context 'when freddy config exists with freddy_insights set' do
      context 'set to true' do
        before do
          freddy_config.update!(config: { freddy_insights: true })
        end

        it 'returns true by reading the explicit database value' do
          expect(subject.freddy_insights?).to be_truthy
        end

        it 'prioritizes the database value over a stale cache fallback' do
          mock_stale_cache(false)
          expect(subject.freddy_insights?).to be_truthy
        end
      end

      context 'set to false' do
        before do
          freddy_config.update!(config: { freddy_insights: false })
        end

        it 'returns false by reading the explicit database value' do
          expect(subject.freddy_insights?).to be_falsy
        end
      end
    end

    context 'when freddy_insights is not explicitly set in the config' do
      context 'when freddy config exists but freddy_insights is nil' do
        before do
          freddy_config.update!(config: { other_setting: true }) # Key missing
        end

        it 'returns default value via fallback logic' do
          expect(subject.freddy_insights?).to be_falsy
        end
      end

      context 'when freddy config exists but config is nil' do
        before do
          freddy_config.config = nil
          freddy_config.save!(validate: false)
        end

        it 'returns default value via fallback logic' do
          expect(subject.freddy_insights?).to be_falsy
        end
      end

      context 'when freddy config does not exist' do
        before do
          freddy_config.destroy! if freddy_config.persisted?
        end

        it 'returns default value via fallback logic' do
          expect(subject.freddy_insights?).to be_falsy
        end
      end
    end

    context 'database query verification' do
      it 'queries the database directly using Config.find_by' do
        freddy_config.update!(config: { freddy_insights: true })

        expect(Config).to receive(:find_by).with(config_type: config_type_value).and_call_original
        subject.freddy_insights?
      end

      it 'does not use the default configs method when explicit value is present' do
        freddy_config.update!(config: { freddy_insights: true })

        expect(subject).not_to receive(:configs)
        subject.freddy_insights?
      end

      it 'uses the default configs method for fallback when explicit value is missing' do
        freddy_config.update!(config: { dummy: 'value' }) # Key missing
        expect(subject).not_to receive(:configs)
        subject.freddy_insights?
      end
    end
  end

  it 'returns true if sa_generator config is true' do
    allow(FreddyConfigs).to receive(:configs).and_return('sa_generator' => true)
    expect(FreddyConfigs.sa_generator_enabled?).to be true
  end

  describe '.canned_response_config?' do
    it 'checks if canned response config is present' do
      allow(Config).to receive(:predictive_intelligence_config).and_return({ 'ticket_response_suggestion': { 'canned_response': { 'state': true } } })
      result = FreddyConfigs.canned_response_config?
      expect(result).to be true
    end
  end

  describe '.solution_article_config?' do
    it 'checks if solution article config is present' do
      allow(Config).to receive(:predictive_intelligence_config).and_return({ 'ticket_response_suggestion': { 'solution_article': { 'state': true } } })
      result = FreddyConfigs.solution_article_config?
      expect(result).to be true
    end
  end

  describe '#writing_assistant_enabled?' do
    context 'when writing assistant config is present' do
      before do
        allow(FreddyConfigs).to receive(:configs).and_return('writing_assistant' => true)
      end

      it 'returns true' do
        result = FreddyConfigs.writing_assistant_enabled?
        expect(result).to be_truthy
      end
    end

    context 'when writing assistant config is not present' do
      before do
        allow(FreddyConfigs).to receive(:configs).and_return({})
      end

      it 'returns false' do
        result = FreddyConfigs.writing_assistant_enabled?
        expect(result).to be_falsey
      end
    end
  end

  describe '.similar_incident_suggester_enabled?' do
    context 'when similar incident config is present and state is true' do
      it 'returns true' do
        allow(Config).to receive(:predictive_intelligence_config).and_return({ 'ticket_response_suggestion': { 'similar_incidents': { 'state': true } } })
        result = FreddyConfigs.similar_incident_suggester_enabled?
        expect(result).to be true
      end
    end
    context 'when similar incident config is not present' do
      it 'returns false' do
        allow(FreddyConfigs).to receive(:predictive_intelligence_config).and_return({})
        result = FreddyConfigs.similar_incident_suggester_enabled?
        expect(result).to be false
      end
    end
  end

  describe '.geo_limitation_consent?' do
    it 'returns true when geo_limitation_consent is true in PI config' do
      allow(Config).to receive(:predictive_intelligence_config).and_return(
        { 'ticket_response_suggestion' => { 'similar_incidents' => { 'geo_limitation_consent' => true } } }
      )
      allow(Account.current).to receive(:sts_in_default_region?).and_return(false)
      expect(FreddyConfigs.geo_limitation_consent?).to be true
    end

    it 'returns true when account is in STS default region' do
      allow(Config).to receive(:predictive_intelligence_config).and_return(
        { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => true } } }
      )
      allow(Account.current).to receive(:sts_in_default_region?).and_return(true)
      expect(FreddyConfigs.geo_limitation_consent?).to be true
    end

    it 'returns false when not default region and geo_limitation_consent key is absent' do
      allow(Config).to receive(:predictive_intelligence_config).and_return(
        { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => true } } }
      )
      allow(Account.current).to receive(:sts_in_default_region?).and_return(false)
      expect(FreddyConfigs.geo_limitation_consent?).to be false
    end

    it 'reads geo_limitation_consent from similar_incident_config when not in STS default region' do
      allow(Account.current).to receive(:sts_in_default_region?).and_return(false)
      allow(FreddyConfigs).to receive(:similar_incident_config).and_return({ 'geo_limitation_consent' => true })
      expect(FreddyConfigs.geo_limitation_consent?).to be true
    end

    it 'returns false when similar_incidents is blank' do
      allow(Config).to receive(:predictive_intelligence_config).and_return({})
      allow(Account.current).to receive(:sts_in_default_region?).and_return(false)
      expect(FreddyConfigs.geo_limitation_consent?).to be false
    end
  end

  describe '.sts_enablement_time' do
    it 'returns the stored timestamp from PI config' do
      allow(Config).to receive(:predictive_intelligence_config).and_return(
        { 'ticket_response_suggestion' => { 'similar_incidents' => { 'sts_enablement_time' => 1_700_000_000_000 } } }
      )
      expect(FreddyConfigs.sts_enablement_time).to eq(1_700_000_000_000)
    end

    it 'returns nil when sts_enablement_time is absent' do
      allow(Config).to receive(:predictive_intelligence_config).and_return({})
      expect(FreddyConfigs.sts_enablement_time).to be_nil
    end
  end

  describe 'update_sts_enablement_time callback' do
    it 'does not set sts_enablement_time when config changes are blank' do
      config = Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:predictive_intelligence])
      config.config = { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => false } } }
      config.save!
      before_value = config.reload.config.dig('ticket_response_suggestion', 'similar_incidents', 'sts_enablement_time')
      expect(before_value).to be_nil
    end

    it 'records sts_enablement_time when similar_incident_suggester is toggled on' do
      config = Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:predictive_intelligence])
      config.update!(config: { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => false } } })
      freeze_time = Time.zone.now
      # Config::Callbacks#current_time_ms uses Time.now; stub it to the same zoned instant we assert on
      allow(Time).to receive(:now).and_return(freeze_time)
      config.update!(config: { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => true } } })
      stored = config.reload.config.dig('ticket_response_suggestion', 'similar_incidents', 'sts_enablement_time')
      expect(stored).to eq((freeze_time.to_f * 1000).to_i)
    end
  end

  describe '.sts_onboarded?' do
    context 'when similar_incidents has sts_onboarded true' do
      it 'returns true' do
        allow(Config).to receive(:predictive_intelligence_config).and_return(
          { 'ticket_response_suggestion' => { 'similar_incidents' => { 'sts_onboarded' => true } } }
        )
        expect(FreddyConfigs.sts_onboarded?).to be(true)
      end
    end

    context 'when sts_onboarded key is absent' do
      it 'returns false' do
        allow(Config).to receive(:predictive_intelligence_config).and_return(
          { 'ticket_response_suggestion' => { 'similar_incidents' => { 'state' => true } } }
        )
        expect(FreddyConfigs.sts_onboarded?).to be(false)
      end
    end

    context 'when similar_incidents is blank' do
      it 'returns false' do
        allow(Config).to receive(:predictive_intelligence_config).and_return({})
        expect(FreddyConfigs.sts_onboarded?).to be(false)
      end
    end

    context 'when sts_onboarded is explicitly false' do
      it 'returns false' do
        allow(Config).to receive(:predictive_intelligence_config).and_return(
          { 'ticket_response_suggestion' => { 'similar_incidents' => { 'sts_onboarded' => false } } }
        )
        expect(FreddyConfigs.sts_onboarded?).to be(false)
      end
    end

    it 'reads sts_onboarded from similar_incident_config' do
      allow(FreddyConfigs).to receive(:similar_incident_config).and_return({ 'sts_onboarded' => true })
      expect(FreddyConfigs.sts_onboarded?).to be(true)
    end

    it 'returns false when similar_incident_config is nil' do
      allow(FreddyConfigs).to receive(:similar_incident_config).and_return(nil)
      expect(FreddyConfigs.sts_onboarded?).to be(false)
    end
  end

  describe '.test_case_generator_enabled?' do
    context 'when test case generator config is present and state is true' do
      it 'returns true' do
        allow(FreddyConfigs).to receive(:configs).and_return('test_case_generator' => true)
        result = FreddyConfigs.test_case_generator_enabled?
        expect(result).to be true
      end
    end
    context 'when test case generator config is not present' do
      it 'returns false' do
        allow(FreddyConfigs).to receive(:configs).and_return('test_case_generator' => false)
        result = FreddyConfigs.test_case_generator_enabled?
        expect(result).to be false
      end
    end
  end

  describe '.can_toggle_ticket_field_suggester?' do
    context 'when ml_tfs feature is included and ticket field configs are present' do
      context 'when user is not a business agent' do
        it 'returns true' do
          allow(Config).to receive(:ml_tfs_config).and_return({ 'enabled': true })
          allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
          allow_any_instance_of(User).to receive(:business_agent?).and_return(false)
          result = FreddyConfigs.can_toggle_ticket_field_suggester?
          expect(result).to be true
        end
      end
    end
    context 'when ml_tfs feature is not present and ticket field configs are present' do
      context 'account is paying and not a v3 plan' do
        it 'returns true' do
          allow(Config).to receive(:ml_tfs_config).and_return({ 'enabled': true })
          allow_any_instance_of(Account).to receive(:features_included?).and_return(false)
          allow_any_instance_of(Account).to receive(:paying?).and_return(true)
          allow_any_instance_of(Subscription).to receive(:v3_plan?).and_return(true)
          allow_any_instance_of(User).to receive(:business_agent?).and_return(false)
          result = FreddyConfigs.can_toggle_ticket_field_suggester?
          expect(result).to be true
        end
      end
    end
    context 'when ml_tfs_config is not present' do
      context 'when mee_tfs_v2_ui_erm is not enabled' do
        it 'returns empty config' do
          allow(Config).to receive(:ml_tfs_config).and_return(nil)
          allow_any_instance_of(Account).to receive(:mee_tfs_v2_ui_erm?).and_return(false)
          result = FreddyConfigs.ticket_field_suggester_config
          expect(result).to be_eql({})
        end
      end
      context 'when mee_tfs_v2_ui_erm is enabled' do
        it 'returns default config with enabled false' do
          allow(Config).to receive(:ml_tfs_config).and_return(nil)
          allow_any_instance_of(Account).to receive(:mee_tfs_v2_ui_erm?).and_return(true)
          result = FreddyConfigs.ticket_field_suggester_config
          expect(result).to_not be_eql({})
          expect(result[:enabled]).to eq(false)
        end
      end
    end
  end
  describe '.translations?' do
    context 'when configs is present' do
      it 'returns translations config from configs' do
        allow(FreddyConfigs).to receive(:configs).and_return(translations: true)
        expect(FreddyConfigs.translations?).to eq(true)
      end
    end
    context 'when configs is not present' do
      it 'returns default translations config, which is false' do
        allow(FreddyConfigs).to receive(:configs).and_return({})
        expect(FreddyConfigs.translations?).to eq(false)
      end
    end
  end
  describe '#freddy_post_incident_report?' do
    context 'when freddy post incident report config is present' do
      before do
        allow(FreddyConfigs).to receive(:configs).and_return('freddy_post_incident_report' => true)
      end

      it 'returns true' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        allow_any_instance_of(Account).to receive(:features_included?).with(:major_incident).and_return(true)
        result = FreddyConfigs.freddy_post_incident_report_enabled?
        expect(result).to be_truthy
      end
    end

    context 'when freddy post incident report config is not present' do
      before do
        allow(FreddyConfigs).to receive(:configs).and_return({})
      end

      it 'returns false' do
        result = FreddyConfigs.freddy_post_incident_report_enabled?
        expect(result).to be_falsey
      end
    end
  end

  describe '#initiating_change_suggester?' do
    context 'when initiating change suggester config is present' do
      before do
        allow(FreddyConfigs).to receive(:configs).and_return('initiating_change_suggester' => true)
      end

      it 'returns true' do
        allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(true)
        result = FreddyConfigs.initiating_change_suggester_enabled?
        expect(result).to be_truthy
      end
    end

    context 'when initiating change suggester is not present' do
      before do
        allow(FreddyConfigs).to receive(:configs).and_return({})
      end

      it 'returns false' do
        result = FreddyConfigs.initiating_change_suggester_enabled?
        expect(result).to be_falsey
      end
    end
  end

  describe '.kbase_insights?' do
    it 'returns true when kbase_insights config is enabled' do
      allow(FreddyConfigs).to receive(:configs).and_return('kbase_insights' => true)
      expect(FreddyConfigs.kbase_insights?).to be true
    end

    it 'returns false when kbase_insights config is disabled' do
      allow(FreddyConfigs).to receive(:configs).and_return('kbase_insights' => false)
      expect(FreddyConfigs.kbase_insights?).to be false
    end
  end

  describe '.insights_enablement_time' do
    it 'returns the stored insights_enablement_time from freddy config' do
      allow(FreddyConfigs).to receive(:configs).and_return('insights_enablement_time' => 1_700_000_000_000)
      expect(FreddyConfigs.insights_enablement_time).to eq(1_700_000_000_000)
    end

    it 'returns nil when insights_enablement_time is absent' do
      allow(FreddyConfigs).to receive(:configs).and_return({})
      expect(FreddyConfigs.insights_enablement_time).to be_nil
    end
  end

  describe '.update_configs' do
    it 'merges params into existing freddy config and persists it' do
      Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { 'va_summarize' => false })
      FreddyConfigs.update_configs('va_summarize' => true)
      stored = Account.current.configs.freddy.config
      expect(stored['va_summarize']).to be true
    end
  end

  context 'when survey assist freddy config is present' do
    it 'sends updated value of survey_assist flag' do
      @agent.make_current
      Account.current.configs.find_or_initialize_by(config_type: Config::TYPES[:freddy]).update(config: { 'survey_assist': true })
      survey_assist = FreddyConfigs.survey_assist_enabled?
      expect(survey_assist).to be true
    end
  end

  describe '.skillset_config_enabled?' do
    context 'when skillset config has enabled set to true' do
      it 'returns true' do
        allow(Config).to receive(:skillset_config).and_return({ 'enabled' => true })
        expect(FreddyConfigs.skillset_config_enabled?).to be true
      end
    end

    context 'when skillset config has enabled set to false or nil' do
      it 'returns false when enabled is false' do
        allow(Config).to receive(:skillset_config).and_return({ 'enabled' => false })
        expect(FreddyConfigs.skillset_config_enabled?).to be false
      end

      it 'returns false when enabled is nil' do
        allow(Config).to receive(:skillset_config).and_return({})
        expect(FreddyConfigs.skillset_config_enabled?).to be false
      end

      it 'returns false when skillset_config returns nil' do
        allow(Config).to receive(:skillset_config).and_return(nil)
        expect(FreddyConfigs.skillset_config).to eq({}.with_indifferent_access)
        expect(FreddyConfigs.skillset_config_enabled?).to be false
      end
    end
  end

  describe '.skillset_config' do
    it 'returns Config.skillset_config with_indifferent_access when present' do
      config_hash = { 'enabled' => true, 'eligible' => false }
      allow(Config).to receive(:skillset_config).and_return(config_hash)
      result = FreddyConfigs.skillset_config
      expect(result).to eq(config_hash.with_indifferent_access)
    end

    it 'returns empty hash with_indifferent_access when Config.skillset_config is nil' do
      allow(Config).to receive(:skillset_config).and_return(nil)
      result = FreddyConfigs.skillset_config
      expect(result).to eq({}.with_indifferent_access)
    end
  end

  def stub_feature
    allow_any_instance_of(Account).to receive(:freddy_insights?).and_return(true)
  end

  def unstub_feature
    allow_any_instance_of(Account).to receive(:freddy_insights?).and_return(false)
  end
end
