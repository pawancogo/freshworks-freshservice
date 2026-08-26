# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester, type: :unit do
  let(:account) do
    double(
      'Account',
      id: 99,
      full_domain: double(to_s: 'a.com'),
      domain: double(to_s: 'a'),
      organisation: nil,
      freddy_copilot_addon?: true,
      freddy_migration_enterprise_addon?: false,
      sts_in_default_region?: false
    )
  end
  let(:user) { instance_double(User, id: 1, name: 'Agent') }
  let(:push_to_central) { instance_double(Freddy::Central::PushToCentral) }
  let(:handler) { described_class.new(account: account) }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(User).to receive(:current).and_return(user)
    allow(FreddyConfigs).to receive(:similar_incident_config).and_return({ 'geo_limitation_consent' => true })
    allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(true)
    allow(Freddy::Central::PushToCentral).to receive(:new).with(account: account, user: user).and_return(push_to_central)
    allow(push_to_central).to receive(:dispatch_feature_event)
  end

  describe '.param_keys' do
    it 'returns PARAM_KEYS for dispatcher update routing' do
      expect(described_class.param_keys).to eq(described_class::PARAM_KEYS)
      expect(described_class.param_keys).to eq(%i[similar_incident_suggester])
    end
  end

  describe '#call' do
    it 'calls PushToCentral with event_info and empty changes/associations on create' do
      handler.call(action: :create)

      expect(push_to_central).to have_received(:dispatch_feature_event).with(
        action: :create,
        feature_name: Freddy::CopilotConstants::CENTRAL_FEATURE_MAPPING[:similar_incident_suggester],
        enabled: true,
        meta: {
          event_info: { geo_limitation_consent: true },
          changes: {},
          associations: {}
        }
      )
    end

    it 'does not dispatch create when freddy_copilot_addon? is false' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)

      handler.call(action: :create)

      expect(push_to_central).not_to have_received(:dispatch_feature_event)
    end

    it 'does not dispatch update when freddy_copilot_addon? is false' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)

      handler.call(action: :update)

      expect(push_to_central).not_to have_received(:dispatch_feature_event)
    end

    it 'dispatches destroy when freddy_copilot_addon? is false (e.g. plan downgrade)' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)

      handler.call(action: :destroy)

      expect(push_to_central).to have_received(:dispatch_feature_event).with(
        hash_including(
          action: :destroy,
          feature_name: Freddy::CopilotConstants::CENTRAL_FEATURE_MAPPING[:similar_incident_suggester],
          enabled: false
        )
      )
    end

    it 'dispatch create when freddy_migration_enterprise_addon? is true' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)
      allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(true)

      handler.call(action: :create)

      expect(push_to_central).to have_received(:dispatch_feature_event)
    end

    it 'dispatch update when freddy_migration_enterprise_addon? is true' do
      allow(account).to receive(:freddy_copilot_addon?).and_return(false)
      allow(account).to receive(:freddy_migration_enterprise_addon?).and_return(true)

      handler.call(action: :update)

      expect(push_to_central).to have_received(:dispatch_feature_event)
    end

    context 'geo_limitation_consent in dispatch meta' do
      it 'sends false when similar_incident config is not present' do
        allow(FreddyConfigs).to receive(:similar_incident_config).and_return(nil)

        handler.call(action: :create)

        expect(push_to_central).to have_received(:dispatch_feature_event).with(
          hash_including(
            meta: hash_including(
              event_info: { geo_limitation_consent: false }
            )
          )
        )
      end

      it 'sends false when geo_limitation_consent is nil' do
        allow(FreddyConfigs).to receive(:similar_incident_config).and_return({ 'state' => true })

        handler.call(action: :create)

        expect(push_to_central).to have_received(:dispatch_feature_event).with(
          hash_including(
            meta: hash_including(
              event_info: { geo_limitation_consent: false }
            )
          )
        )
      end

      it 'sends false when similar_incident config is empty' do
        allow(FreddyConfigs).to receive(:similar_incident_config).and_return({})

        handler.call(action: :create)

        expect(push_to_central).to have_received(:dispatch_feature_event).with(
          hash_including(
            meta: hash_including(
              event_info: { geo_limitation_consent: false }
            )
          )
        )
      end

      it 'sends true when geo_limitation_consent is true' do
        allow(FreddyConfigs).to receive(:similar_incident_config).and_return(
          { 'geo_limitation_consent' => true, 'state' => true }
        )

        handler.call(action: :create)

        expect(push_to_central).to have_received(:dispatch_feature_event).with(
          hash_including(
            meta: hash_including(
              event_info: { geo_limitation_consent: true }
            )
          )
        )
      end

      it 'sends false when geo_limitation_consent is false' do
        allow(FreddyConfigs).to receive(:similar_incident_config).and_return(
          { 'geo_limitation_consent' => false, 'state' => true }
        )

        handler.call(action: :create)

        expect(push_to_central).to have_received(:dispatch_feature_event).with(
          hash_including(
            meta: hash_including(
              event_info: { geo_limitation_consent: false }
            )
          )
        )
      end
    end
  end
end
