# frozen_string_literal: true
require 'rspec'
require 'spec_helper'
RSpec.describe Freddy::GenerativeAi::ResolvedSimilarTicketsSummaryHandler, type: :unit do
  include ChatbotSettingsHelper
  include Ticket::TicketsTestHelper
  include GroupHelper

  let(:ticket) { create_ticket({ status: 2, subject: 'Test Ticket' }) }
  let(:resolved_ticket1) { create_ticket({ status: 4, subject: 'Resolved Ticket 1' }) }
  let(:resolved_ticket2) { create_ticket({ status: 4, subject: 'Resolved Ticket 2' }) }
  let(:resolved_ticket3) { create_ticket({ status: 4, subject: 'Resolved Ticket 3' }) }
  let(:resolved_ticket_ids) { [resolved_ticket1.id, resolved_ticket2.id, resolved_ticket3.id] }
  let(:generated_summary) do
    {
      resolved_similar_tickets: {
        leading_root_causes: [
          {
            'root_cause' => 'Server restart required',
            'citations' => [resolved_ticket1.id, resolved_ticket2.id]
          },
          {
            'root_cause' => 'Cache clearing needed',
            'citations' => [resolved_ticket3.id]
          }
        ],
        next_steps: [
          {
            'next_step' => 'Restart the server',
            'citations' => [resolved_ticket1.id]
          },
          {
            'next_step' => 'Clear application cache',
            'citations' => [resolved_ticket2.id, resolved_ticket3.id]
          }
        ]
      }
    }
  end

  let(:default_params) do
    {
      generated_summary: generated_summary,
      prompt_io_trace_id: '47325728763985',
      context: {
        channel_name: 'test_channel',
        user_id: @agent.id,
        ticket_id: ticket.display_id,
        context_type: 'resolved_similar_tickets_summary',
        lang: 'en',
        resolved_ticket_ids: resolved_ticket_ids
      }
    }
  end

  before_all do
    create_chatbot_setting unless @account.chatbot_setting
  end

  before do
    @account.reload.make_current
    @agent.reload.make_current
    allow(User).to receive(:current).and_return(@agent)
    allow(Account).to receive(:current).and_return(@account)
  end

  after do
    redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_tickets_summary] % {
      account_id: @account.id,
      ticket_display_id: ticket.display_id,
      user_id: @agent.id,
      resolved_ids_hash: Digest::MD5.hexdigest(resolved_ticket_ids.sort.join('_'))
    }
    $redis_others.del(redis_key)
  end

  describe '#post_process' do
    context 'when generated_summary is present and no errors' do
      it 'caches the summary in Redis' do
        allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { success: true }))
        described_class.new(params: default_params).call
        redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_tickets_summary] % {
          account_id: @account.id,
          ticket_display_id: ticket.display_id,
          user_id: @agent.id,
          resolved_ids_hash: Digest::MD5.hexdigest(resolved_ticket_ids.sort.join('_'))
        }
        cached_value = $redis_others.hgetall(redis_key)
        expect(cached_value).not_to be_empty
        expect(cached_value['en']).to be_present
        parsed_cache = JSON.parse(cached_value['en'])
        expect(parsed_cache['root_causes']).to be_an(Array)
        expect(parsed_cache['next_steps']).to be_an(Array)
      end

      it 'calls BaseRedis.add_to_hash with correct parameters' do
        allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { success: true }))
        handler = described_class.new(params: default_params)
        redis_key = handler.send(:resolved_similar_tickets_summary_key)
        locale_key = handler.send(:cache_locale_key)
        expect(BaseRedis).to receive(:add_to_hash).with(
          redis_key,
          locale_key,
          kind_of(String)
        ).and_call_original
        expect(BaseRedis).to receive(:set_expiry).with(
          redis_key,
          Ticket::FreddyTicketConstants::RESOLVED_SIMILAR_TICKETS_SUMMARY_EXPIRY
        ).and_call_original
        handler.call
      end

      it 'sets expiry on cached summary' do
        allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { success: true }))
        described_class.new(params: default_params).call
        redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_tickets_summary] % {
          account_id: @account.id,
          ticket_display_id: ticket.display_id,
          user_id: @agent.id,
          resolved_ids_hash: Digest::MD5.hexdigest(resolved_ticket_ids.sort.join('_'))
        }
        ttl = $redis_others.ttl(redis_key)
        expect(ttl).to be > 0
        expect(ttl).to be <= Ticket::FreddyTicketConstants::RESOLVED_SIMILAR_TICKETS_SUMMARY_EXPIRY
      end

      it 'caches generated_summary_response as JSON string' do
        allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { success: true }))
        handler = described_class.new(params: default_params)
        handler.call
        redis_key = handler.send(:resolved_similar_tickets_summary_key)
        cached_json = $redis_others.hget(redis_key, 'en')
        expect(cached_json).to be_a(String)
        expect { JSON.parse(cached_json) }.not_to raise_error
        parsed = JSON.parse(cached_json)
        expect(parsed).to have_key('root_causes')
        expect(parsed).to have_key('next_steps')
      end
    end

    context 'when generated_summary is blank' do
      let(:empty_summary_params) do
        default_params.merge(
          generated_summary: { resolved_similar_tickets: {} }
        )
      end

      it 'does not cache when root_causes and next_steps are blank' do
        allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { success: true }))
        described_class.new(params: empty_summary_params).call
        redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_tickets_summary] % {
          account_id: @account.id,
          ticket_display_id: ticket.display_id,
          user_id: @agent.id,
          resolved_ids_hash: Digest::MD5.hexdigest(resolved_ticket_ids.sort.join('_'))
        }
        expect($redis_others.exists(redis_key)).to eq(false)
      end

      it 'generated_summary_response returns hash with empty arrays' do
        handler = described_class.new(params: empty_summary_params)
        response = handler.send(:generated_summary_response)
        expect(response).to eq({ root_causes: [], next_steps: [] })
      end

      it 'considers generated_summary_response blank when both arrays are empty' do
        handler = described_class.new(params: empty_summary_params)
        response = handler.send(:generated_summary_response)
        expect(response.values.all?(&:blank?)).to be true
      end
    end

    context 'when errors are present' do
      let(:error_params) do
        default_params.merge(
          error: { code: 400, message: 'ML service unable to generate response' }
        )
      end

      it 'does not cache the summary' do
        allow_any_instance_of(RtsProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: { success: true }))
        described_class.new(params: error_params).call
        redis_key = Ticket::FreddyTicketConstants::REDIS_KEYS[:resolved_similar_tickets_summary] % {
          account_id: @account.id,
          ticket_display_id: ticket.display_id,
          user_id: @agent.id,
          resolved_ids_hash: Digest::MD5.hexdigest(resolved_ticket_ids.sort.join('_'))
        }
        expect($redis_others.exists(redis_key)).to eq(false)
      end
    end
  end

  describe '#generated_summary_response' do
    it 'transforms root_causes correctly' do
      handler = described_class.new(params: default_params)
      response = handler.send(:generated_summary_response)
      expect(response[:root_causes]).to be_an(Array)
      expect(response[:root_causes].length).to eq(2)
      expect(response[:root_causes].first[:root_cause]).to eq('Server restart required')
      expect(response[:root_causes].first[:suggested_tickets]).to be_an(Array)
    end

    it 'transforms next_steps correctly' do
      handler = described_class.new(params: default_params)
      response = handler.send(:generated_summary_response)
      expect(response[:next_steps]).to be_an(Array)
      expect(response[:next_steps].length).to eq(2)
      expect(response[:next_steps].first[:next_step]).to eq('Restart the server')
      expect(response[:next_steps].first[:suggested_tickets]).to be_an(Array)
    end
  end

  describe '#transform_root_causes' do
    it 'returns empty array when leading_root_causes is not present' do
      params = default_params.merge(
        generated_summary: { resolved_similar_tickets: {} }
      )
      handler = described_class.new(params: params)
      expect(handler.send(:transform_root_causes)).to eq([])
    end

    it 'transforms each root cause with citations' do
      handler = described_class.new(params: default_params)
      root_causes = handler.send(:transform_root_causes)
      expect(root_causes.first).to have_key(:root_cause)
      expect(root_causes.first).to have_key(:suggested_tickets)
      expect(root_causes.first[:suggested_tickets]).to be_an(Array)
    end

    it 'skips blank root causes in the array' do
      params = default_params.merge(
        generated_summary: {
          resolved_similar_tickets: {
            leading_root_causes: [
              {
                'root_cause' => 'Valid root cause',
                'citations' => [resolved_ticket1.id]
              },
              nil,
              {},
              {
                'root_cause' => 'Another valid root cause',
                'citations' => [resolved_ticket2.id]
              }
            ],
            next_steps: []
          }
        }
      )
      handler = described_class.new(params: params)
      root_causes = handler.send(:transform_root_causes).compact
      expect(root_causes.length).to eq(2)
      expect(root_causes.map { |rc| rc[:root_cause] }).to eq(['Valid root cause', 'Another valid root cause'])
    end
  end

  describe '#transform_next_steps' do
    it 'returns empty array when next_steps is not present' do
      params = default_params.merge(
        generated_summary: { resolved_similar_tickets: {} }
      )
      handler = described_class.new(params: params)
      expect(handler.send(:transform_next_steps)).to eq([])
    end

    it 'transforms each next step with citations' do
      handler = described_class.new(params: default_params)
      next_steps = handler.send(:transform_next_steps)
      expect(next_steps.first).to have_key(:next_step)
      expect(next_steps.first).to have_key(:suggested_tickets)
      expect(next_steps.first[:suggested_tickets]).to be_an(Array)
    end

    it 'skips blank next steps in the array' do
      params = default_params.merge(
        generated_summary: {
          resolved_similar_tickets: {
            leading_root_causes: [],
            next_steps: [
              {
                'next_step' => 'Valid next step',
                'citations' => [resolved_ticket1.id]
              },
              nil,
              {},
              {
                'next_step' => 'Another valid next step',
                'citations' => [resolved_ticket2.id]
              }
            ]
          }
        }
      )
      handler = described_class.new(params: params)
      next_steps = handler.send(:transform_next_steps).compact
      expect(next_steps.length).to eq(2)
      expect(next_steps.map { |ns| ns[:next_step] }).to eq(['Valid next step', 'Another valid next step'])
    end
  end

  describe '#suggested_tickets_hash' do
    it 'returns empty array when citations are blank' do
      handler = described_class.new(params: default_params)
      expect(handler.send(:suggested_tickets_hash, [])).to eq([])
      expect(handler.send(:suggested_tickets_hash, nil)).to eq([])
    end

    it 'fetches and renders tickets by IDs' do
      handler = described_class.new(params: default_params)
      ticket_ids = [resolved_ticket1.id, resolved_ticket2.id]
      result = handler.send(:suggested_tickets_hash, ticket_ids)
      expect(result).to be_an(Array)
      expect(result.length).to eq(2)
      expect(result.first).to have_key(:id)
      expect(result.first).to have_key(:human_display_id)
    end

    it 'only returns tickets from current account' do
      handler = described_class.new(params: default_params)
      ticket_ids = [resolved_ticket1.id, 999999]
      result = handler.send(:suggested_tickets_hash, ticket_ids)
      expect(result.length).to eq(1)
    end
  end

  describe '#resolved_similar_tickets_summary_key' do
    it 'generates correct Redis key with all parameters' do
      handler = described_class.new(params: default_params)
      redis_key = handler.send(:resolved_similar_tickets_summary_key)
      expect(redis_key).to include(@account.id.to_s)
      expect(redis_key).to include(ticket.display_id.to_s)
      expect(redis_key).to include(@agent.id.to_s)
      expect(redis_key).to include('resolved_similar_tickets_summary')
    end

    it 'includes MD5 hash of resolved ticket IDs' do
      handler = described_class.new(params: default_params)
      redis_key = handler.send(:resolved_similar_tickets_summary_key)
      expected_hash = Digest::MD5.hexdigest(resolved_ticket_ids.sort.join('_'))
      expect(redis_key).to include(expected_hash)
    end
  end

  describe '#generate_resolved_ids_hash' do
    it 'generates consistent MD5 hash for same IDs' do
      handler1 = described_class.new(params: default_params)
      handler2 = described_class.new(params: default_params)
      hash1 = handler1.send(:generate_resolved_ids_hash)
      hash2 = handler2.send(:generate_resolved_ids_hash)
      expect(hash1).to eq(hash2)
    end

    it 'generates same hash regardless of ID order' do
      params1 = default_params.merge(
        context: default_params[:context].merge(resolved_ticket_ids: [1, 2, 3])
      )
      params2 = default_params.merge(
        context: default_params[:context].merge(resolved_ticket_ids: [3, 2, 1])
      )
      handler1 = described_class.new(params: params1)
      handler2 = described_class.new(params: params2)
      expect(handler1.send(:generate_resolved_ids_hash)).to eq(handler2.send(:generate_resolved_ids_hash))
    end
  end

  describe '#cache_locale_key' do
    it 'returns target language for current locale' do
      handler = described_class.new(params: default_params)
      allow(I18n).to receive(:locale).and_return(:en)
      expect(handler.send(:cache_locale_key)).to eq('en')
    end

    it 'maps special locales correctly' do
      handler = described_class.new(params: default_params)
      allow(I18n).to receive(:locale).and_return(:'pt-BR')
      locale_key = handler.send(:cache_locale_key)
      expect(locale_key).to be_a(String)
    end
  end
end
