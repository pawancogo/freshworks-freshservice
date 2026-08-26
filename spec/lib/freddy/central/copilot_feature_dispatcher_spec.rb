# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::Central::CopilotFeatureDispatcher, type: :unit do
  let(:account) { instance_double(Account, id: 1) }

  def stub_both_copilot_handlers(sts_handler, tfs_handler)
    allow(Freddy::Central::CopilotFeatureHandlerFactory).to receive(:build) do |key, **kwargs|
      expect(kwargs[:account]).to eq(account)
      case key
      when :similar_incident_suggester then sts_handler
      when :ticket_field_suggester then tfs_handler
      else raise ArgumentError, "unexpected handler key: #{key.inspect}"
      end
    end
  end

  describe '.handle_addon_feature_create' do
    before { allow(Account).to receive(:current).and_return(account) }

    it 'does not raise' do
      sts = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      tfs = instance_double(Freddy::Central::CopilotFeatureHandlers::TicketFieldSuggester)
      stub_both_copilot_handlers(sts, tfs)
      allow(sts).to receive(:call)
      allow(tfs).to receive(:call)

      expect { described_class.handle_addon_feature_create }.not_to raise_error
    end

    it 'invokes both copilot handlers for create' do
      sts = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      tfs = instance_double(Freddy::Central::CopilotFeatureHandlers::TicketFieldSuggester)
      stub_both_copilot_handlers(sts, tfs)
      allow(sts).to receive(:call)
      allow(tfs).to receive(:call)

      described_class.handle_addon_feature_create

      expect(sts).to have_received(:call).with(action: :create)
      expect(tfs).to have_received(:call).with(action: :create)
    end
  end

  describe '.handle_addon_feature_destroy' do
    before { allow(Account).to receive(:current).and_return(account) }

    it 'invokes both copilot handlers for destroy' do
      sts = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      tfs = instance_double(Freddy::Central::CopilotFeatureHandlers::TicketFieldSuggester)
      stub_both_copilot_handlers(sts, tfs)
      allow(sts).to receive(:call)
      allow(tfs).to receive(:call)

      described_class.handle_addon_feature_destroy

      expect(sts).to have_received(:call).with(action: :destroy)
      expect(tfs).to have_received(:call).with(action: :destroy)
    end
  end

  describe 'entry points' do
    before { allow(Account).to receive(:current).and_return(account) }

    it 'does not raise for create, destroy, or update' do
      sts = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      tfs = instance_double(Freddy::Central::CopilotFeatureHandlers::TicketFieldSuggester)
      stub_both_copilot_handlers(sts, tfs)
      allow(sts).to receive(:call)
      allow(tfs).to receive(:call)

      expect { described_class.handle_addon_feature_create }.not_to raise_error
      expect { described_class.handle_addon_feature_destroy }.not_to raise_error
      expect do
        described_class.handle_addon_feature_update(params: { similar_incident_suggester: true })
      end.not_to raise_error
    end

    it 'raises ArgumentError for invalid action' do
      allow(Rails.logger).to receive(:warn)

      expect do
        described_class.send(:process_feature_routes, :patch)
      end.to raise_error(ArgumentError, /\[CopilotFeatureDispatcher\] invalid action/)
    end
  end

  describe 'handler registry and param_keys' do
    before { allow(Account).to receive(:current).and_return(account) }

    it 'invokes both copilot handlers for create and destroy' do
      sts = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      tfs = instance_double(Freddy::Central::CopilotFeatureHandlers::TicketFieldSuggester)
      stub_both_copilot_handlers(sts, tfs)
      allow(sts).to receive(:call)
      allow(tfs).to receive(:call)

      described_class.handle_addon_feature_create
      described_class.handle_addon_feature_destroy

      expect(sts).to have_received(:call).with(action: :create)
      expect(tfs).to have_received(:call).with(action: :create)
      expect(sts).to have_received(:call).with(action: :destroy)
      expect(tfs).to have_received(:call).with(action: :destroy)
    end

    it 'skips update when no param_keys match' do
      handler = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      allow(Freddy::Central::CopilotFeatureHandlerFactory).to receive(:build).and_return(handler)
      allow(handler).to receive(:call)

      described_class.handle_addon_feature_update(params: { other_key: true })

      expect(handler).not_to have_received(:call)
    end

    it 'runs update when a param_key matches' do
      sts = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      tfs = instance_double(Freddy::Central::CopilotFeatureHandlers::TicketFieldSuggester)
      stub_both_copilot_handlers(sts, tfs)
      allow(sts).to receive(:call)
      allow(tfs).to receive(:call)

      update_params = { similar_incident_suggester: false }
      described_class.handle_addon_feature_update(params: update_params)

      expect(sts).to have_received(:call).with(action: :update)
      expect(tfs).not_to have_received(:call)
    end

    it 'runs TicketFieldSuggester update when ticket_field_suggester is in params' do
      sts = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      tfs = instance_double(Freddy::Central::CopilotFeatureHandlers::TicketFieldSuggester)
      stub_both_copilot_handlers(sts, tfs)
      allow(sts).to receive(:call)
      allow(tfs).to receive(:call)

      update_params = { ticket_field_suggester: true }
      described_class.handle_addon_feature_update(params: update_params)

      expect(tfs).to have_received(:call).with(action: :update)
      expect(sts).not_to have_received(:call)
    end

    it 'skips update when params are blank (no matching handler keys)' do
      handler = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      allow(Freddy::Central::CopilotFeatureHandlerFactory).to receive(:build).and_return(handler)
      allow(handler).to receive(:call)

      described_class.handle_addon_feature_update(params: nil)
      described_class.handle_addon_feature_update(params: {})

      expect(handler).not_to have_received(:call)
    end

    it 'does not route geo_limitation_consent alone to SimilarIncidentSuggester (not in UPDATE_HANDLER_KEYS)' do
      handler = instance_double(Freddy::Central::CopilotFeatureHandlers::SimilarIncidentSuggester)
      allow(Freddy::Central::CopilotFeatureHandlerFactory).to receive(:build).and_return(handler)
      allow(handler).to receive(:call)

      described_class.handle_addon_feature_update(params: { geo_limitation_consent: true })

      expect(handler).not_to have_received(:call)
    end
  end
end
