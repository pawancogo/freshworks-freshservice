# frozen_string_literal: true

# FS-367166 — Freddy Copilot ML / Central / Karafka integration
#
# Outbound (ML-facing): feature lifecycle uses Freddy::Central::PushToCentral → FreshPipe
#   (payload_type: feature_create | feature_update | feature_destroy).
# Inbound (from Central/Kafka): ApplicationConsumer reads data.payload_type as the routing key;
#   Karafka message metadata carries topic, partition, offset, timestamp (see ThreadData).
#
require_relative '../../integration_spec_helper'
require 'karafka/testing/rspec/helpers'
require 'middleware/karafka/configuration'

RSpec.describe 'Freddy Copilot ML / Kafka integration (FS-367166)', type: :request, ticket_id: 'FS-367166' do
  include ::Karafka::Testing::RSpec::Helpers

  let(:account) { Account.fetch_by_id(1) }
  let(:central_similar_incident_name) { Freddy::CopilotConstants::CENTRAL_FEATURE_MAPPING[:similar_incident_suggester] }

  before_all do
    Karafka::App.routes.clear
    Karafka::App.routes.draw do
      topic 'freddy-copilot-fs367166-integration' do
        consumer Freddy::CopilotConsumer
        dead_letter_queue(max_retries: 1)
      end
    end
  end

  after(:all) do
    Karafka::App.routes.clear
  end

  subject(:consumer) { karafka.consumer_for('freddy-copilot-fs367166-integration') }

  around do |example|
    Sidekiq::Testing.fake! { example.run }
  end

  # Mirrors FreddyCopilotFeature#dispatch_central_freddy_* without touching add-on DB paths that
  # require JSON_MERGE_PATCH (MySQL 8+ / 5.7.22+); product outcome is identical for Central.
  def stub_sts_geo_and_freddy_configs(freddy_addon: true, similar_enabled: true, tfs_unification: true)
    allow_any_instance_of(Account).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
    allow_any_instance_of(Account).to receive(:freddy_copilot_addon?).and_return(freddy_addon)
    allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(tfs_unification)
    allow(FreddyConfigs).to receive(:similar_incident_config).and_return({ 'geo_limitation_consent' => true })
    allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?).and_return(similar_enabled)
  end

  def parsed_message_payload(message)
    raw = message.payload
    raw.is_a?(String) ? JSON.parse(raw) : raw
  end

  def assert_mandatory_kafka_signal(message, event_type:, topic: 'freddy-copilot-fs367166-integration')
    meta = message.metadata
    expect(meta.topic).to eq(topic)
    expect(meta.partition).to be_a(Integer)
    expect(meta.offset).to be_a(Integer)
    expect(meta.timestamp).to be_present
    payload = parsed_message_payload(message)
    expect(payload.dig('data', 'payload_type')).to eq(event_type)
  end

  def capture_freshpipe_jobs
    jobs = []
    allow(LoadBalancedSidekiqWorker).to receive(:enqueue) do |worker, args|
      jobs << [worker, args] if worker == FreshPipe
    end
    jobs
  end

  describe 'Karafka inbound: mandatory metadata + event_type (payload_type)' do
    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: account.id.to_s).and_return(account)
    end

    it 'exposes topic, partition, offset, timestamp, and payload_type on the consumed message' do
      inner = {
        'uuid' => SecureRandom.uuid,
        'model_properties' => {
          'name' => central_similar_incident_name,
          'account_id' => account.id
        }
      }
      envelope = {
        'data' => {
          'account_id' => account.id,
          'service' => 'freshservice',
          'payload_type' => 'ex_feature_onboard',
          'payload' => inner
        }
      }
      karafka.produce(envelope.to_json, partition: 2, offset: 42, timestamp: Time.utc(2026, 3, 30, 12, 0, 0))

      msg = karafka.consumer_messages.last
      assert_mandatory_kafka_signal(msg, event_type: 'ex_feature_onboard')
      expect(msg.metadata.partition).to eq(2)
      expect(msg.metadata.offset).to eq(42)
    end
  end

  describe 'Inbound consumer: ex_feature_onboard (STS onboarding / training-complete signal)' do
    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: account.id.to_s).and_return(account)
      allow(Account.current).to receive(:ai_copilot_sts_geo_slider?).and_return(true)
    end

    after do
      account.make_current
      Config.destroy_predictive_intelligence! if Config.respond_to?(:destroy_predictive_intelligence!)
    end

    it 'processes Central onboard signal and persists sts_onboarded' do
      inner = {
        'uuid' => SecureRandom.uuid,
        'action' => 'onboard',
        'model_properties' => {
          'name' => central_similar_incident_name,
          'account_id' => account.id
        }
      }
      envelope = {
        'data' => {
          'account_id' => account.id,
          'service' => 'freshservice',
          'payload_type' => 'ex_feature_onboard',
          'payload' => inner
        }
      }

      expect { karafka.produce(envelope.to_json); consumer.consume }.not_to raise_error

      # Karafka middleware clears thread locals after consume; Config reads Account.current via Current.configs.
      account.make_current

      expect(
        Config.predictive_intelligence_config.dig('ticket_response_suggestion', 'similar_incidents', 'sts_onboarded')
      ).to be(true)
    end
  end

  describe 'Inbound consumer: fs_copilot_usage_metric' do
    before do
      account.make_current
      allow(Account).to receive(:find_by).with(id: account.id.to_s).and_return(account)
      allow(Account.current).to receive(:used_co_pilot_count).and_return(Freddy::CopilotConstants::MIN_USED_LICENSE_THRESHOLD)
      allow(BaseRedis).to receive(:save_full_hash_in_key_with_expiry).and_return(true)
    end

    it 'processes usage metric payload without error' do
      inner = {
        'uuid' => SecureRandom.uuid,
        'model_properties' => {
          'month' => '2026-01',
          'ticket_summary_count' => 1,
          'similar_incident_suggester_count' => 1
        }
      }
      envelope = {
        'data' => {
          'account_id' => account.id,
          'service' => 'freshservice',
          'payload_type' => 'fs_copilot_usage_metric',
          'payload' => inner
        }
      }

      expect { karafka.produce(envelope.to_json); consumer.consume }.not_to raise_error
    end
  end

  describe 'Outbound Central / FreshPipe: lifecycle (create / destroy)' do
    before do
      account.make_current
      stub_sts_geo_and_freddy_configs(freddy_addon: true, similar_enabled: true)
    end

    context 'when Freddy Copilot add-on is assigned (maps to Add-on Purchased / Plan Upgrade with add-on)' do
      it 'enqueues FreshPipe with feature_create for Similar Tickets (STS)' do
        jobs = capture_freshpipe_jobs
        Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_create

        matching = jobs.any? do |_w, a|
          next false unless a.dig(:params, :payload_type) == 'feature_create'
          props = a.dig(:params, :payload, :model_properties) || a.dig(:params, :payload, 'model_properties')
          next false unless props
          (props[:name] || props['name']) == central_similar_incident_name
        end
        expect(matching).to be(true)
      end
    end

    context 'when Freddy Copilot add-on is removed (maps to Add-on Removed / Account Deactivation / Plan Downgrade outcome)' do
      it 'enqueues FreshPipe with feature_destroy for Similar Tickets (STS)' do
        jobs = capture_freshpipe_jobs
        Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_destroy

        matching = jobs.any? do |_w, a|
          next false unless a.dig(:params, :payload_type) == 'feature_destroy'
          props = a.dig(:params, :payload, :model_properties) || a.dig(:params, :payload, 'model_properties')
          next false unless props
          (props[:name] || props['name']) == central_similar_incident_name
        end
        expect(matching).to be(true)
      end

      it 'still enqueues feature_destroy when addon flag is already false (plan downgrade after billing cleared addon)' do
        stub_sts_geo_and_freddy_configs(freddy_addon: false, similar_enabled: true)
        jobs = capture_freshpipe_jobs
        Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_destroy

        matching = jobs.any? do |_w, a|
          next false unless a.dig(:params, :payload_type) == 'feature_destroy'
          props = a.dig(:params, :payload, :model_properties) || a.dig(:params, :payload, 'model_properties')
          next false unless props
          (props[:name] || props['name']) == central_similar_incident_name
        end
        expect(matching).to be(true)
      end
    end

    context 'when account is reactivated with Copilot still entitled (maps to Reactivation + Create)' do
      it 'dispatches create-style Central payloads via feature create' do
        jobs = capture_freshpipe_jobs
        Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_destroy
        Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_create

        create_jobs = jobs.select { |_w, a| a.dig(:params, :payload_type) == 'feature_create' }
        # One feature_create per registered handler (STS + TFS).
        expect(create_jobs.size).to eq(2)

        names = create_jobs.filter_map do |_w, a|
          props = a.dig(:params, :payload, :model_properties) || a.dig(:params, :payload, 'model_properties')
          next unless props

          props[:name] || props['name']
        end
        expect(names).to contain_exactly(
          central_similar_incident_name,
          Freddy::CopilotConstants::CENTRAL_FEATURE_MAPPING[:ticket_field_suggester]
        )
      end
    end
  end

  describe 'Outbound Central / FreshPipe: configuration (feature_update)' do
    before do
      account.make_current
      stub_sts_geo_and_freddy_configs(freddy_addon: true, similar_enabled: true)
    end

    it 'emits sequential feature_update events reflecting latest FreddyConfigs state' do
      # Avoid and_return(true, false): extra calls to similar_incident_suggester_enabled? make the sequence slip,
      # and `true && nil` omits `enabled` on the payload (build_model_properties skips when enabled is nil).
      call_seq = 0
      allow(FreddyConfigs).to receive(:similar_incident_suggester_enabled?) do
        call_seq += 1
        call_seq == 1
      end

      jobs = capture_freshpipe_jobs
      Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_update(params: { similar_incident_suggester: true })
      Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_update(params: { similar_incident_suggester: false })

      update_jobs = jobs.select { |_w, a| (a.dig(:params, :payload_type) || a.dig(:params, 'payload_type')) == 'feature_update' }
      expect(update_jobs.size).to eq(2)
      params_hash = update_jobs.last[1][:params] || update_jobs.last[1]['params'] || {}
      inner = params_hash[:payload] || params_hash['payload'] || {}
      mp = inner.with_indifferent_access[:model_properties]
      expect(mp).to be_a(Hash)
      expect(mp.with_indifferent_access[:enabled]).to be(false)
    end
  end

  describe 'Trial accounts' do
    it 'uses the same FreshPipe create path when subscription is in trial' do
      account.make_current
      allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
      stub_sts_geo_and_freddy_configs(freddy_addon: true, similar_enabled: true)

      jobs = capture_freshpipe_jobs
      Freddy::Central::CopilotFeatureDispatcher.handle_addon_feature_create

      expect(jobs.any? { |_w, a| a.dig(:params, :payload_type) == 'feature_create' }).to be(true)
    end
  end
end
