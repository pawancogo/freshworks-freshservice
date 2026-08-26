# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ServiceBot::ExperienceHandler::Gchat::FeedbackSnapshot, type: :unit do
  let(:trace_id) { 'trace-abc' }
  let(:gchat_body) { { 'cards' => [{ 'card' => {} }] } }
  let(:body) { { 'GCHAT' => gchat_body } }

  let(:template_params) do
    {
      trace_id: trace_id,
      feedback_controls: { show_thumbs_up: true, show_thumbs_down: true }
    }
  end

  before do
    allow(Account).to receive(:current).and_return(double(id: 42))
    allow(BaseRedis).to receive(:set_key_and_expiry)
    # Stub the Redis key format directly so this spec doesn't depend on the constant being defined.
    stub_const('Redis::RedisKeys::GCHAT_FEEDBACK_SNAPSHOT', 'GCHAT_FEEDBACK_SNAPSHOT:%{account_id}:%{trace_id}')
  end

  describe '.cache_card_for_feedback_update' do
    context 'when feedback thumbs + trace_id + body are all present' do
      it 'writes the gchat body JSON to redis at the account+trace scoped key' do
        expect(BaseRedis).to receive(:set_key_and_expiry).with(
          "GCHAT_FEEDBACK_SNAPSHOT:42:#{trace_id}",
          gchat_body.to_json,
          24.hours
        )
        described_class.cache_card_for_feedback_update(template_params: template_params, body: body)
      end
    end

    context 'when feedback_controls has neither thumbs up nor thumbs down' do
      # Without thumbs buttons the solution card has nothing to strip later, so there is no point
      # snapshotting it.
      it 'writes nothing to redis' do
        params = { trace_id: trace_id, feedback_controls: { hide_raise_a_ticket: true } }
        expect(BaseRedis).not_to receive(:set_key_and_expiry)
        described_class.cache_card_for_feedback_update(template_params: params, body: body)
      end
    end

    context 'when trace_id is blank' do
      # Trace id is what MESSAGE_DELIVERED / experience clicks use to find this snapshot later.
      it 'writes nothing to redis' do
        params = template_params.merge(trace_id: '')
        expect(BaseRedis).not_to receive(:set_key_and_expiry)
        described_class.cache_card_for_feedback_update(template_params: params, body: body)
      end
    end

    # The body envelope shape is fixed by +MessagePayloadFactory#body+:
    # +{ realm.upcase => render_block_kit }+ -- so for GChat the outer key
    # is always uppercase 'GCHAT'. If callers ever hand in a non-GChat body
    # (e.g. a Slack envelope by mistake), the lookup misses and we skip
    # silently rather than poisoning the snapshot cache.
    context 'when the body has no GCHAT key' do
      it 'writes nothing to redis' do
        expect(BaseRedis).not_to receive(:set_key_and_expiry)
        described_class.cache_card_for_feedback_update(template_params: template_params, body: { 'SLACK' => gchat_body })
      end
    end

    context 'when template_params uses string keys' do
      # The feedback_controls/trace_id lookup is bilingual (symbol OR string) so the module can be
      # fed either the raw factory output or a HWIA.
      let(:template_params) { { 'trace_id' => trace_id, 'feedback_controls' => { 'show_thumbs_down' => true } } }

      it 'still captures the gchat body' do
        expect(BaseRedis).to receive(:set_key_and_expiry)
        described_class.cache_card_for_feedback_update(template_params: template_params, body: body)
      end
    end
  end

  describe '.extract_gchat_body' do
    # Defensive guard for callers that hand in a raw String / nil / array (e.g.
    # if a future template builder ever returns a non-Hash body). Without the
    # +respond_to?(:with_indifferent_access)+ check we'd raise NoMethodError
    # mid-pipeline; instead we silently return nil and the caller skips the
    # write.
    it 'returns nil when body does not respond_to(:with_indifferent_access)' do
      expect(described_class.extract_gchat_body('not-a-hash')).to be_nil
    end

    it 'returns nil for nil body' do
      expect(described_class.extract_gchat_body(nil)).to be_nil
    end

    it 'pulls the uppercase GCHAT key (the canonical MessagePayloadFactory#body shape) out of a plain hash' do
      expect(described_class.extract_gchat_body('GCHAT' => gchat_body)).to eq(gchat_body)
    end

    # The lowercase fallback was removed -- +MessagePayloadFactory#body+ always
    # uses +realm.upcase+ as the envelope key, so a lowercase 'gchat' key is
    # never produced by production code.
    it 'returns nil for a lowercase gchat key (no longer accepted)' do
      expect(described_class.extract_gchat_body('gchat' => gchat_body)).to be_nil
    end
  end

  describe '.feedback_thumbs?' do
    it 'returns truthy when show_thumbs_up is set' do
      expect(described_class.feedback_thumbs?({ feedback_controls: { show_thumbs_up: true } })).to be_truthy
    end

    it 'returns truthy when show_thumbs_down is set' do
      expect(described_class.feedback_thumbs?({ feedback_controls: { show_thumbs_down: true } })).to be_truthy
    end

    it 'returns falsey when neither is set' do
      expect(described_class.feedback_thumbs?({ feedback_controls: {} })).to be_falsey
    end

    it 'returns falsey when feedback_controls is absent altogether' do
      expect(described_class.feedback_thumbs?({})).to be_falsey
    end
  end
end
