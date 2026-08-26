# frozen_string_literal: true

require 'spec_helper'
require_relative 'portal_intent_params_helper'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Portal::SolutionArticlesIntent, type: :unit do
  include PortalIntentParamsHelper

  before do
    stub_const('ServiceBot::FREDDY_GENAI_SA_STATUSES', %w[SUMMARIZED PROCESSED])
  end

  describe '#template_name' do
    context 'when should process articles' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'SUMMARIZED', articles: [{ id: 1 }])) }
      it 'returns :solution_article' do
        expect(intent_instance.send(:template_name)).to eq(:solution_article)
      end
    end

    context 'when should not process articles' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'INVALID', articles: [])) }
      it 'returns :simple_message' do
        expect(intent_instance.send(:template_name)).to eq(:simple_message)
      end
    end
  end

  describe '#template_params' do
    context 'when should process articles' do
      context 'when summary_response_status? is true' do
        let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'SUMMARIZED', articles: [{ id: 1 }])) }
        before do
          stub_const('ServiceBot::SUMMARIZATION_STATUS', 'SUMMARIZED')
        end
        it 'returns feedback params with :feedback_and_raise_ticket' do
          template_params = intent_instance.send(:template_params)
          expect(template_params).to have_key(:feedback)
          expect(template_params[:feedback]).to eq(:feedback_and_raise_ticket)
        end
      end
    end

    context 'when should not process articles' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'INVALID', articles: [])) }
      it 'returns raise ticket message' do
        allow(I18n).to receive(:t).with('answer_bot.templates.raise_a_ticket_message').and_return('Raise a ticket')
        template_params = intent_instance.send(:template_params)
        expect(template_params).to have_key(:message)
        expect(template_params[:message]).to eq('Raise a ticket')
        expect(template_params[:raise_a_ticket]).to eq(true)
      end
    end

    context 'when need_more_context? is true with SORRY_RESPONSE' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'SORRY_RESPONSE', articles: [])) }
      it 'returns { need_more_context: true }' do
        template_params = intent_instance.send(:template_params)
        expect(template_params).to eq({ need_more_context: true })
      end
    end

    context 'when need_more_context? is true with NEED_MORE_CONTEXT_RESPONSE' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'NEED_MORE_CONTEXT_RESPONSE', articles: [])) }
      it 'returns { need_more_context: true }' do
        template_params = intent_instance.send(:template_params)
        expect(template_params).to eq({ need_more_context: true })
      end
    end

    context 'when need_more_context? is false' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'INVALID', articles: [{ id: 1 }])) }
      it 'does not return need_more_context and falls to else block' do
        allow(I18n).to receive(:t).with('answer_bot.templates.raise_a_ticket_message').and_return('Raise a ticket')
        template_params = intent_instance.send(:template_params)
        expect(template_params).not_to have_key(:need_more_context)
        expect(template_params).to have_key(:message)
        expect(template_params[:message]).to eq('Raise a ticket')
        expect(template_params[:raise_a_ticket]).to eq(true)
      end
    end
  end

  describe '#should_process_articles?' do
    context 'when status is valid and content is available' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'SUMMARIZED', articles: [{ id: 1 }])) }
      it 'returns true' do
        expect(intent_instance.send(:should_process_articles?)).to be true
      end
    end

    context 'when status is invalid' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'INVALID', articles: [{ id: 1 }])) }
      it 'returns false' do
        expect(intent_instance.send(:should_process_articles?)).to be false
      end
    end

    context 'when no content is available' do
      let(:intent_instance) { described_class.new(params: solution_articles_params(status: 'SUMMARIZED', articles: [], summarized_content: nil)) }
      it 'returns false' do
        expect(intent_instance.send(:should_process_articles?)).to be false
      end
    end
  end
end
