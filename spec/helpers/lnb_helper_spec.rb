# frozen_string_literal: true

require 'spec_helper'

RSpec.describe LnbHelper, type: :helper do
  let(:user) do
    double('User', blank?: false, module_preferences_from_cache: raw_prefs)
  end
  let(:account) do
    double('Account', blank?: false, emb_lnb_customisation?: emb_lnb_enabled)
  end
  let(:agent) do
    double('Agent', module_preferences_from_cache: raw_prefs)
  end
  let(:raw_prefs) { {} }
  let(:emb_lnb_enabled) { true }
  let(:merged_widgets) { [{ 'identifier' => 'dashboard', 'pinned' => true, 'locked' => true }] }
  let(:merge_service) { instance_double(DynamicUi::MergeService, call: merged_widgets) }

  before do
    allow(helper).to receive(:current_user).and_return(user)
    allow(user).to receive(:agent).and_return(agent)
    allow(helper).to receive(:current_account).and_return(account)
  end

  describe '#compute_lnb_preferences' do
    it 'returns nil when current_user is blank' do
      allow(helper).to receive(:current_user).and_return(nil)
      expect(DynamicUi::MergeService).not_to receive(:new)
      expect(helper.compute_lnb_preferences).to be_nil
    end

    it 'returns nil when current_account is blank' do
      allow(helper).to receive(:current_account).and_return(nil)
      expect(DynamicUi::MergeService).not_to receive(:new)
      expect(helper.compute_lnb_preferences).to be_nil
    end

    it 'returns nil when emb_lnb_customisation is disabled' do
      allow(account).to receive(:emb_lnb_customisation?).and_return(false)
      expect(DynamicUi::MergeService).not_to receive(:new)
      expect(helper.compute_lnb_preferences).to be_nil
    end

    it 'builds MergeService with lnb config, saved prefs slice, user, account and returns widgets hash' do
      prefs = { 'widgets' => [{ 'identifier' => 'tickets', 'pinned' => false }] }
      lnb_config = DynamicUi::WidgetConfig::MODULE_MAP['lnb']

      expect(DynamicUi::MergeService).to receive(:new).with(
        config: lnb_config,
        saved_prefs: prefs,
        user: user,
        account: account,
        module_type: 'lnb'
      ).and_return(merge_service)

      allow(agent).to receive(:module_preferences_from_cache).and_return({ 'lnb' => prefs })
      expect(helper.compute_lnb_preferences).to eq({ widgets: merged_widgets })
    end

    it 'passes nil saved_prefs when user has no lnb entry in module_preferences_from_cache' do
      expect(DynamicUi::MergeService).to receive(:new).with(
        config: DynamicUi::WidgetConfig::MODULE_MAP['lnb'],
        saved_prefs: nil,
        user: user,
        account: account,
        module_type: 'lnb'
      ).and_return(merge_service)

      expect(helper.compute_lnb_preferences).to eq({ widgets: merged_widgets })
    end

    it 'passes nil saved_prefs when current_user has no agent (safe navigation)' do
      allow(user).to receive(:agent).and_return(nil)
      expect(DynamicUi::MergeService).to receive(:new).with(
        config: DynamicUi::WidgetConfig::MODULE_MAP['lnb'],
        saved_prefs: nil,
        user: user,
        account: account,
        module_type: 'lnb'
      ).and_return(merge_service)

      expect(helper.compute_lnb_preferences).to eq({ widgets: merged_widgets })
    end

    it 'passes nil saved_prefs when agent cache payload is nil' do
      allow(agent).to receive(:module_preferences_from_cache).and_return(nil)
      expect(DynamicUi::MergeService).to receive(:new).with(
        config: DynamicUi::WidgetConfig::MODULE_MAP['lnb'],
        saved_prefs: nil,
        user: user,
        account: account,
        module_type: 'lnb'
      ).and_return(merge_service)

      expect(helper.compute_lnb_preferences).to eq({ widgets: merged_widgets })
    end
  end

  describe '#bootstrap_lnb_preferences' do
    it 'delegates to compute_lnb_preferences and returns the same payload' do
      allow(DynamicUi::MergeService).to receive(:new).and_return(merge_service)
      expect(helper.bootstrap_lnb_preferences).to eq({ widgets: merged_widgets })
    end

    it 'memoizes so MergeService is only constructed once per helper instance' do
      allow(DynamicUi::MergeService).to receive(:new).and_return(merge_service)
      expect(DynamicUi::MergeService).to receive(:new).once

      helper.bootstrap_lnb_preferences
      helper.bootstrap_lnb_preferences
    end

    it 'returns the same object on repeated calls' do
      allow(DynamicUi::MergeService).to receive(:new).and_return(merge_service)
      first = helper.bootstrap_lnb_preferences
      second = helper.bootstrap_lnb_preferences
      expect(second).to be(first)
    end
  end
end
