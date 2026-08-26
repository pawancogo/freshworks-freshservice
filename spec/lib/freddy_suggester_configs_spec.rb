# frozen_string_literal: true
require 'spec_helper'

RSpec.describe FreddySuggesterConfigs do
  context 'when params include ticket_field_suggester' do
    it 'updates ml_tfs ticket field suggester configs' do
      params = ActionController::Parameters.new({
        ticket_field_suggester: true
      })
      allow(Config).to receive(:ml_tfs=)
      allow(Freddy::Central::CopilotFeatureDispatcher).to receive(:handle_addon_feature_update)
      allow(Account.current).to receive(:tfs_unification?).and_return(false)
      allow(FreddyConfigs).to receive(:ticket_field_suggester_config).and_return({ 'enabled' => false }.with_indifferent_access)
      FreddySuggesterConfigs.new(params: params).update
      expect(Config).to have_received(:ml_tfs=).with(enabled: true)
      expect(Freddy::Central::CopilotFeatureDispatcher).to have_received(:handle_addon_feature_update).with(params: params)
    end

    it 'calls CopilotFeatureDispatcher with params when ticket_field_suggester updates' do
      params = ActionController::Parameters.new({ ticket_field_suggester: true })
      allow(Config).to receive(:ml_tfs=)
      allow(Account.current).to receive(:tfs_unification?).and_return(false)
      allow(FreddyConfigs).to receive(:ticket_field_suggester_config).and_return({ 'enabled' => false }.with_indifferent_access)
      expect(Freddy::Central::CopilotFeatureDispatcher).to receive(:handle_addon_feature_update).with(params: params)

      FreddySuggesterConfigs.new(params: params).update
    end

    context 'new flow (tfs_unification? = true)', :sidekiq_testing_inline do
      let(:tfs_helper) { instance_double(Freddy::Central::TicketFieldSuggesterHelper) }

      before do
        allow(Account.current).to receive(:tfs_unification?).and_return(true)
        allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(tfs_helper)
        allow(tfs_helper).to receive(:activate_tfs_fields)
        allow(Freddy::Central::CopilotFeatureDispatcher).to receive(:handle_addon_feature_update)
      end

      it 'calls activate_tfs_fields when ml_tfs_config is nil' do
        params = ActionController::Parameters.new({ ticket_field_suggester: true })
        allow(Config).to receive(:ml_tfs_config).and_return(nil)
        allow(Config).to receive(:ml_tfs=)

        FreddySuggesterConfigs.new(params: params).update

        expect(tfs_helper).to have_received(:activate_tfs_fields)
        expect(Config).not_to have_received(:ml_tfs=)
        expect(Freddy::Central::CopilotFeatureDispatcher).to have_received(:handle_addon_feature_update).with(params: params)
      end

      it 'calls activate_tfs_fields when ml_tfs_config is nil even when toggling OFF' do
        params = ActionController::Parameters.new({ ticket_field_suggester: false })
        allow(Config).to receive(:ml_tfs_config).and_return(nil)
        allow(Config).to receive(:ml_tfs=)

        FreddySuggesterConfigs.new(params: params).update

        expect(tfs_helper).to have_received(:activate_tfs_fields)
        expect(Config).not_to have_received(:ml_tfs=)
        expect(Freddy::Central::CopilotFeatureDispatcher).to have_received(:handle_addon_feature_update).with(params: params)
      end

      it 'updates enabled on existing config row and dispatches feature-update' do
        params = ActionController::Parameters.new({ ticket_field_suggester: false })
        existing_config = { 'enabled' => true, 'fields' => ['group_id'] }
        allow(Config).to receive(:ml_tfs_config).and_return(existing_config)
        allow(Config).to receive(:ml_tfs=)

        FreddySuggesterConfigs.new(params: params).update

        expect(Config).to have_received(:ml_tfs=).with(hash_including('enabled' => false))
        expect(tfs_helper).not_to have_received(:activate_tfs_fields)
        expect(Freddy::Central::CopilotFeatureDispatcher).to have_received(:handle_addon_feature_update).with(params: params)
      end
    end
  end

  context 'when params include similar_incident_suggester' do
    it 'updates predictive intelligence - similar incident configs' do
      params = ActionController::Parameters.new({
        similar_incident_suggester: true
      })
      allow(Config).to receive(:predictive_intelligence_config).and_return({})
      allow(Config).to receive(:predictive_intelligence=)
      allow(Freddy::Central::CopilotFeatureDispatcher).to receive(:handle_addon_feature_update)
      FreddySuggesterConfigs.new(params: params).update
      expect(Config).to have_received(:predictive_intelligence=).with(
        hash_including(
          'ticket_response_suggestion' => hash_including(
            'similar_incidents' => hash_including('state' => true)
          )
        )
      )
      expect(Freddy::Central::CopilotFeatureDispatcher).to have_received(:handle_addon_feature_update).with(params: params)
    end

    it 'calls CopilotFeatureDispatcher with params for similar incident updates' do
      params = ActionController::Parameters.new({ similar_incident_suggester: true })
      allow(Config).to receive(:predictive_intelligence=)
      expect(Freddy::Central::CopilotFeatureDispatcher).to receive(:handle_addon_feature_update).with(params: params)

      FreddySuggesterConfigs.new(params: params).update
    end
  end

  context 'geo_limitation_consent (set when ai_copilot_sts_geo_slider is on)' do
    let(:pi_config) do
      {
        'ticket_response_suggestion' => {
          'similar_incidents' => { 'state' => false, 'geo_limitation_consent' => false }
        }
      }
    end

    def stub_account_geo_slider(on:)
      account = double('account_for_geo_slider')
      allow(account).to receive(:ai_copilot_sts_geo_slider?).and_return(on)
      allow(Account).to receive(:current).and_return(account)
    end

    before do
      allow(Config).to receive(:predictive_intelligence_config).and_return(pi_config)
      allow(Config).to receive(:predictive_intelligence=)
      allow(Freddy::Central::CopilotFeatureDispatcher).to receive(:handle_addon_feature_update)
    end

    it 'sets geo_limitation_consent to true when sts geo slider is on' do
      stub_account_geo_slider(on: true)
      params = ActionController::Parameters.new(similar_incident_suggester: true)
      FreddySuggesterConfigs.new(params: params).update
      expect(Config).to have_received(:predictive_intelligence=).with(
        hash_including(
          'ticket_response_suggestion' => hash_including(
            'similar_incidents' => hash_including('geo_limitation_consent' => true, 'state' => true)
          )
        )
      )
    end

    it 'leaves geo_limitation_consent true when it was already true and sts geo slider is on' do
      pi_config['ticket_response_suggestion']['similar_incidents']['geo_limitation_consent'] = true
      stub_account_geo_slider(on: true)
      params = ActionController::Parameters.new(similar_incident_suggester: true)
      FreddySuggesterConfigs.new(params: params).update
      expect(Config).to have_received(:predictive_intelligence=).with(
        hash_including(
          'ticket_response_suggestion' => hash_including(
            'similar_incidents' => hash_including('geo_limitation_consent' => true)
          )
        )
      )
    end

    it 'does not set geo_limitation_consent when ai_copilot_sts_geo_slider is off' do
      stub_account_geo_slider(on: false)
      params = ActionController::Parameters.new(similar_incident_suggester: true)
      FreddySuggesterConfigs.new(params: params).update
      expect(Config).to have_received(:predictive_intelligence=).with(
        hash_including(
          'ticket_response_suggestion' => hash_including(
            'similar_incidents' => hash_including('state' => true)
          )
        )
      )
      expect(pi_config.dig('ticket_response_suggestion', 'similar_incidents', 'geo_limitation_consent')).to eq(false)
    end
  end
end
