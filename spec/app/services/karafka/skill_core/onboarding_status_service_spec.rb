# frozen_string_literal: true

require 'rails_helper'
require 'karafka/skill_core/onboarding_status_service'

describe Karafka::SkillCore::OnboardingStatusService, type: :service do
  let(:event) { 'onboarding_status' }
  let(:service) { described_class.new(event: event, payload: payload) }
  let(:account) { double('Account', id: 123) }
  let(:initial_skill_config) { { 'enabled' => true, 'eligible' => false, 'is_migration_done' => false, 'is_computation_done' => false } }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(FreddyConfigs).to receive(:agent_skills_config).and_return(initial_skill_config)
    allow(::Config).to receive(:skill=)
    allow(Rails.logger).to receive(:warn)
    allow(Rails.logger).to receive(:info)
    allow(Rails.logger).to receive(:error)
  end

  describe '#call' do
    context 'with valid payload' do
      context 'when status is eligible' do
        let(:payload) { { 'status' => 'eligible' } }

        it 'updates skill config with eligible=true' do
          expected_config = initial_skill_config.dup
          expected_config['eligible'] = true

          service.call

          expect(::Config).to have_received(:skill=).with(expected_config)
        end

        it 'logs successful update' do
          service.call

          expect(Rails.logger).to have_received(:info).with(
            /\[SkillRouting\]: Updated skill config eligible=true for account 123 with config/
          )
        end

        it 'does not log warnings' do
          service.call

          expect(Rails.logger).not_to have_received(:warn)
        end
      end

      context 'when status is migrated' do
        let(:payload) { { 'status' => 'migrated' } }

        it 'updates skill config with is_migration_done=true' do
          expected_config = initial_skill_config.dup
          expected_config['is_migration_done'] = true

          service.call

          expect(::Config).to have_received(:skill=).with(expected_config)
        end

        it 'logs successful update' do
          service.call

          expect(Rails.logger).to have_received(:info).with(
            /\[SkillRouting\]: Updated skill config migrated=true for account 123 with config/
          )
        end
      end

      context 'when status is computation_complete' do
        let(:payload) { { 'status' => 'computation_complete' } }

        it 'updates skill config with is_computation_done=true' do
          expected_config = initial_skill_config.dup
          expected_config['is_computation_done'] = true

          service.call

          expect(::Config).to have_received(:skill=).with(expected_config)
        end

        it 'logs successful update' do
          service.call

          expect(Rails.logger).to have_received(:info).with(
            /\[SkillRouting\]: Updated skill config computation_complete=true for account 123 with config/
          )
        end
      end

      context 'when FreddyConfigs returns nil' do
        let(:payload) { { 'status' => 'eligible' } }

        before do
          allow(FreddyConfigs).to receive(:agent_skills_config).and_return(nil)
        end

        it 'handles nil config gracefully and logs error' do
          expect { service.call }.not_to raise_error
          expect(Rails.logger).to have_received(:error).with(
            /\[SkillRouting\]: Error updating skill config for account 123:/
          )
        end
      end
    end

    context 'with invalid payload' do
      context 'when payload is not a hash' do
        let(:payload) { 'invalid_string' }

        it 'logs warning for invalid payload' do
          service.call

          expect(Rails.logger).to have_received(:warn).with(
            "[SkillRouting]: Invalid payload for account #{account.id} - Payload: \"invalid_string\""
          )
        end
      end

      context 'when payload is nil' do
        let(:payload) { nil }

        it 'logs warning for invalid payload' do
          service.call

          expect(Rails.logger).to have_received(:warn).with(
            "[SkillRouting]: Invalid payload for account #{account.id} - Payload: nil"
          )
          expect(::Config).not_to have_received(:skill=)
        end
      end

      context 'when payload has no status' do
        let(:payload) { { 'other_field' => 'value' } }

        it 'logs warning for invalid payload' do
          service.call

          expect(Rails.logger).to have_received(:warn).with(
            /\[SkillRouting\]: Invalid payload for account 123 - Payload:/
          )
        end
      end

      context 'when payload has empty status' do
        let(:payload) { { 'status' => '' } }

        it 'logs warning for invalid payload' do
          service.call

          expect(Rails.logger).to have_received(:warn).with(
            /\[SkillRouting\]: Invalid payload for account 123 - Payload:/
          )
        end
      end

      context 'when payload has invalid status' do
        let(:payload) { { 'status' => 'invalid_status' } }

        it 'logs warning for invalid payload' do
          service.call

          expect(Rails.logger).to have_received(:warn).with(
            /\[SkillRouting\]: Invalid payload for account 123 - Payload:/
          )
        end
      end
    end

    context 'when update_config raises an error' do
      let(:payload) { { 'status' => 'eligible' } }
      let(:error_message) { 'Database connection failed' }

      before do
        allow(::Config).to receive(:skill=).and_raise(StandardError, error_message)
      end

      it 'logs the error and does not raise' do
        expect { service.call }.not_to raise_error

        expect(Rails.logger).to have_received(:error).with(
          "[SkillRouting]: Error updating skill config for account 123: #{error_message}"
        )
      end

      it 'still attempts to update the config' do
        service.call

        expect(::Config).to have_received(:skill=)
      end
    end

    context 'when FreddyConfigs raises an error' do
      let(:payload) { { 'status' => 'eligible' } }
      let(:error_message) { 'Config fetch failed' }

      before do
        allow(FreddyConfigs).to receive(:agent_skills_config).and_raise(StandardError, error_message)
      end

      it 'logs the error and does not raise' do
        expect { service.call }.not_to raise_error

        expect(Rails.logger).to have_received(:error).with(
          "[SkillRouting]: Error updating skill config for account 123: #{error_message}"
        )
      end
    end
  end

  describe '#valid_payload?' do
    subject { service.send(:valid_payload?) }

    context 'with valid payloads' do
      %w[eligible migrated computation_complete].each do |status|
        context "when status is #{status}" do
          let(:payload) { { 'status' => status } }

          it { is_expected.to be true }
        end
      end
    end

    context 'with invalid payloads' do
      context 'when payload is not a hash' do
        let(:payload) { 'string' }

        it { is_expected.to be false }
      end

      context 'when payload is nil' do
        let(:payload) { nil }

        it { is_expected.to be false }
      end

      context 'when status is missing' do
        let(:payload) { { 'other_field' => 'value' } }

        it { is_expected.to be false }
      end

      context 'when status is empty' do
        let(:payload) { { 'status' => '' } }

        it { is_expected.to be false }
      end

      context 'when status is nil' do
        let(:payload) { { 'status' => nil } }

        it { is_expected.to be false }
      end

      context 'when status is not in valid statuses' do
        let(:payload) { { 'status' => 'invalid_status' } }

        it { is_expected.to be false }
      end
    end
  end

  describe 'VALID_STATUSES constant' do
    it 'contains the expected status values' do
      expect(described_class::VALID_STATUSES).to eq(%w[eligible migrated computation_complete])
    end

    it 'is frozen' do
      expect(described_class::VALID_STATUSES).to be_frozen
    end
  end

  describe 'initialization' do
    let(:payload) { { 'status' => 'eligible' } }
    it 'inherits from SyncService' do
      expect(described_class.superclass).to eq(Karafka::SkillCore::SyncService)
    end

    it 'has access to event and payload from parent class' do
      expect(service.event).to eq(event)
      expect(service.payload).to eq(payload)
    end
  end
end
