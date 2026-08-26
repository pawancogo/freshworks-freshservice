# frozen_string_literal: true

require 'spec_helper'
module GettingStarted
  RSpec.describe AccountOnboardingValidation do
    describe '#validate_save_params' do
      context 'with valid params' do

        it 'validate params' do
          validation = described_class.new({'onboarding' => { 'setup_email' => true, 'invite_agents' => true }, 'recommended_features' => { 'ticketing' => { 'resolve_ticket' => true } } })
          expect(validation).to be_valid
        end

        it 'validate onboarding params' do
          params = {'onboarding' => { 'setup_email' => true }}
          validation = AccountOnboardingValidation.new(params)
          expect(validation).to be_valid
        end

        it 'validate recommended features params' do
          params = {'recommended_features' => { 'ticketing' => { 'resolve_ticket' => true } } }
          validation = AccountOnboardingValidation.new(params)
          expect(validation).to be_valid
        end
      end

      context 'with invalid params' do
        it 'returns error when step name is invalid' do
          params = {recommended_features: {invalid_step_name: {setup_email: true}}}
          validation = AccountOnboardingValidation.new(params)
          expect(validation.valid?).to eq(false)
          expect(validation.errors.messages[:invalid_step]).to eq(['Invalid step name'])
        end
      end
    end
  end
end
