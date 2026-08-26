# frozen_string_literal: true
require 'spec_helper'

module GettingStarted
  RSpec.describe AccountOnboardingHelper do
    let(:helper) { Object.new.extend(AccountOnboardingHelper) }

    describe '#fetch_all_steps' do
      it 'returns all steps' do
        steps = helper.send(:fetch_all_steps)
        expect(steps).to have_key(:onboarding)
        expect(steps).to have_key(:recommended_features)
        expect(steps).to have_key(:more_recommendations)
      end

      context 'when industry is MSP' do
        it 'includes MSP data in more_recommendations' do
          allow(helper).to receive(:progress_config).and_return({ personalization: { q2: ['option1'], q3: ['option10'] } }) # segment: smb, Industry: msp
          expect(helper.send(:fetch_all_steps)[:more_recommendations]).to have_key('msp')
        end
      end

      context 'when industry is healthcare' do
        it 'includes HIPPA data in more_recommendations' do
          allow(helper).to receive(:progress_config).and_return({ personalization: { q2: ['option1'], q3: ['option3'] } }) # segment: smb, Industry: healthcare
          expect(helper.send(:fetch_all_steps)[:more_recommendations]).to have_key('hippa')
        end
      end

      context 'when data is saved in the database' do
        it 'returns true for resolve_ticket in recommended_features' do
          allow(helper).to receive(:progress_config).and_return({ 'recommended_features' => { 'ticketing' => { 'resolve_ticket' => true } } })
          expect(helper.send(:fetch_all_steps)[:recommended_features]['ticketing']['resolve_ticket']).to eq(true)
        end
      end
    end

    describe '#compute_steps' do
      it 'includes setup_email in onboarding steps' do
        expect(helper.send(:compute_steps, AccountOnboardingSteps.onboarding, { 'setup_email' => true })).to have_key('setup_email')
      end

      it 'does not have project_management key if step is empty' do
        expect(helper.send(:compute_steps, {'project_management' => {}}, {})).not_to have_key('project_management')
      end
    end

    describe '#group_steps_by_completion_status' do
      it 'group steps by completed and incompleted status' do
        steps_hash = { recommended_features: { ticketing: { create_ticket: true }, onboarding: { setup_email: false } } }
        result = helper.send(:group_steps_by_completion_status, steps_hash: steps_hash)
        expect(result[:completed_steps]).to match_array([:create_ticket])
        expect(result[:incomplete_steps]).to match_array([:setup_email])
      end

      it 'handles empty steps_hash' do
        result = helper.send(:group_steps_by_completion_status, steps_hash: {})
        expect(result[:completed_steps]).to match_array([])
        expect(result[:incomplete_steps]).to match_array([])
      end
    end
  end
end
