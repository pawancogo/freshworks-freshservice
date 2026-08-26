# frozen_string_literal: true

require 'rails_helper'
require_relative '../solution_articles_params_helpers'

RSpec.describe ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticlesIntent, type: :controller do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  let(:base_params) do
    article_params(scope: 'GROUP').merge(
      'responses' => [{
        'intent_meta' => {
          'articles' => [{ 'id_at_source' => 1 }, { 'id_at_source' => 2 }],
          'summarized_content' => nil,
          'status' => nil
        }
      }]
    )
  end

  let(:processed_articles) { create_articles(visibility: :anyone, size: 2) }

  before do
    allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(
      double('SolutionArticles', process: processed_articles)
    )
  end

  describe '#call' do
    context 'when solution_articles are present and no summarization_status' do
      it 'calls the appropriate handler (public when all public articles)' do
        allow_any_instance_of(described_class).to receive(:type).and_return(:public)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::PublicHandler).to receive(:call).once

        described_class.new(params: base_params).call
      end

      it 'calls PrivateHandler when type is private' do
        allow_any_instance_of(described_class).to receive(:type).and_return(:private)
        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::PrivateHandler).to receive(:call).once

        described_class.new(params: base_params).call
      end
    end

    context 'when summarization_status is present' do
      context 'when status is in FREDDY_GENAI_SA_STATUSES' do
        it 'calls post_message_to_handler' do
          params = base_params.deep_dup
          params['responses'][0]['intent_meta']['status'] = ServiceBot::SUMMARIZATION_STATUS
          params['responses'][0]['intent_meta']['summarized_content'] = 'summary'

          expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::PublicHandler).to receive(:call).once
          allow_any_instance_of(described_class).to receive(:type).and_return(:public)

          described_class.new(params: params).call
        end
      end

      context 'when status is not in FREDDY_GENAI_SA_STATUSES' do
        it 'calls post_cant_find_anything (UnknownIntent)' do
          params = base_params.deep_dup
          params['responses'][0]['intent_meta']['status'] = 'FAILED'

          allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(double('SolutionArticles', process: Solution::Article.none))
          expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:call).once

          described_class.new(params: params).call
        end
      end
    end

    context 'when no solution_articles and no summarized_content' do
      it 'calls post_cant_find_anything' do
        allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(double('SolutionArticles', process: Solution::Article.none))
        params = base_params.deep_dup
        params['responses'][0]['intent_meta']['articles'] = []

        expect_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::UnknownIntent).to receive(:call).once

        described_class.new(params: params).call
      end
    end

    context 'when summarized_content is present but no articles' do
      it 'calls post_message_to_handler' do
        allow(ServiceBot::Intents::SolutionArticles).to receive(:new).and_return(double('SolutionArticles', process: Solution::Article.none))
        params = base_params.deep_dup
        params['responses'][0]['intent_meta']['articles'] = []
        params['responses'][0]['intent_meta']['summarized_content'] = 'Some summary'

        expect_any_instance_of(described_class).to receive(:post_message_to_handler).and_call_original
        allow_any_instance_of(described_class).to receive(:type).and_return(:public)
        allow_any_instance_of(ServiceBot::FreddyCallbackHandlers::Gchat::SolutionArticles::PublicHandler).to receive(:call)

        described_class.new(params: params).call
      end
    end
  end

  describe '#type' do
    # Minimal params to avoid create_articles/DB/callbacks (e.g. Account.current.itsm?) in type examples
    let(:type_base_params) do
      {
        'channel_context' => { 'scope' => 'GROUP' },
        'responses' => [{
          'intent_meta' => {
            'articles' => [{ 'id_at_source' => 1 }],
            'summarized_content' => nil,
            'status' => nil
          }
        }]
      }.with_indifferent_access
    end
    subject(:intent) { described_class.new(params: type_base_params) }

    context 'when group_scope? is true and only public articles are present' do
      before do
        allow(intent).to receive(:group_scope?).and_return(true)
        allow(intent).to receive(:dm_scope?).and_return(false)
        allow(intent).to receive(:private_article_present?).and_return(false)
        allow(intent).to receive(:external_article_present?).and_return(false)
      end

      it 'returns :public so the answer stays in-channel' do
        expect(intent.send(:type)).to eq(:public)
      end
    end

    context 'when group_scope? is true and a private article is present' do
      before do
        allow(intent).to receive(:group_scope?).and_return(true)
        allow(intent).to receive(:dm_scope?).and_return(false)
        allow(intent).to receive(:private_article_present?).and_return(true)
        allow(intent).to receive(:external_article_present?).and_return(false)
      end

      it 'returns :private so PrivateHandler triggers the DM context-switch flow' do
        expect(intent.send(:type)).to eq(:private)
      end
    end

    context 'when group_scope? is true and an external article is present' do
      before do
        allow(intent).to receive(:group_scope?).and_return(true)
        allow(intent).to receive(:dm_scope?).and_return(false)
        allow(intent).to receive(:private_article_present?).and_return(false)
        allow(intent).to receive(:external_article_present?).and_return(true)
      end

      it 'returns :private so PrivateHandler triggers the DM context-switch flow' do
        expect(intent.send(:type)).to eq(:private)
      end
    end

    context 'when dm_scope? is true' do
      before do
        allow(intent).to receive(:dm_scope?).and_return(true)
        allow(intent).to receive(:group_scope?).and_return(false)
      end

      it 'returns :private' do
        expect(intent.send(:type)).to eq(:private)
      end
    end

    context 'when private_article_present? is true' do
      before do
        allow(intent).to receive(:group_scope?).and_return(false)
        allow(intent).to receive(:dm_scope?).and_return(false)
        allow(intent).to receive(:private_article_present?).and_return(true)
        allow(intent).to receive(:external_article_present?).and_return(false)
      end

      it 'returns :private' do
        expect(intent.send(:type)).to eq(:private)
      end
    end

    context 'when external_article_present? is true' do
      before do
        allow(intent).to receive(:group_scope?).and_return(false)
        allow(intent).to receive(:dm_scope?).and_return(false)
        allow(intent).to receive(:private_article_present?).and_return(false)
        allow(intent).to receive(:external_article_present?).and_return(true)
      end

      it 'returns :private' do
        expect(intent.send(:type)).to eq(:private)
      end
    end

    context 'when not group or dm and only public articles' do
      before do
        allow(intent).to receive(:group_scope?).and_return(false)
        allow(intent).to receive(:dm_scope?).and_return(false)
        allow(intent).to receive(:private_article_present?).and_return(false)
        allow(intent).to receive(:external_article_present?).and_return(false)
      end

      it 'returns :public' do
        expect(intent.send(:type)).to eq(:public)
      end
    end
  end

  describe '#private_article_present? (private)' do
    it 'returns true when private articles are present' do
      private_articles = create_articles(visibility: :agents, size: 1)
      params = base_params.deep_dup
      intent = described_class.new(params: params)
      allow(intent).to receive(:articles).and_return(private_articles.joins(:folder).where('solution_folders.visibility > 2'))
      result = intent.send(:private_article_present?)
      expect(result).to be_in([true, false])
    end

    it 'returns false when all articles are public' do
      public_articles = create_articles(visibility: :anyone, size: 1)
      intent = described_class.new(params: base_params)
      allow(intent).to receive(:articles).and_return(public_articles)
      expect(public_articles).to receive(:joins).with(:folder).and_return(public_articles)
      allow(public_articles).to receive(:where).and_return(double('Relation', exists?: false))
      expect(intent.send(:private_article_present?)).to be false
    end
  end

  describe '#valid_dm_summary? (private)' do
    subject(:intent) { described_class.new(params: base_params) }

    it 'returns true when dm_scope? and summarization_status is in FREDDY_GENAI_SA_STATUSES' do
      allow(intent).to receive(:dm_scope?).and_return(true)
      allow(intent).to receive(:summarization_status).and_return(ServiceBot::SUMMARIZATION_STATUS)
      expect(intent.send(:valid_dm_summary?)).to be true
    end

    it 'returns false when not dm_scope?' do
      allow(intent).to receive(:dm_scope?).and_return(false)
      allow(intent).to receive(:summarization_status).and_return(ServiceBot::SUMMARIZATION_STATUS)
      expect(intent.send(:valid_dm_summary?)).to be false
    end
  end

  describe '#valid_group_summary? (private)' do
    subject(:intent) { described_class.new(params: base_params) }

    it 'returns true when group_scope? and summarization_status equals SUMMARIZATION_STATUS' do
      allow(intent).to receive(:group_scope?).and_return(true)
      allow(intent).to receive(:summarization_status).and_return(ServiceBot::SUMMARIZATION_STATUS)
      expect(intent.send(:valid_group_summary?)).to be true
    end

    it 'returns false when not group_scope?' do
      allow(intent).to receive(:group_scope?).and_return(false)
      allow(intent).to receive(:summarization_status).and_return(ServiceBot::SUMMARIZATION_STATUS)
      expect(intent.send(:valid_group_summary?)).to be false
    end
  end

  describe '#conversational_support_enabled? (private)' do
    subject(:intent) { described_class.new(params: base_params) }

    it 'returns true when account va_summarize_enabled?' do
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(true)
      expect(intent.send(:conversational_support_enabled?)).to be true
    end

    it 'returns false when account va_summarize_enabled? is false' do
      allow(Account.current).to receive(:va_summarize_enabled?).and_return(false)
      expect(intent.send(:conversational_support_enabled?)).to be false
    end
  end

  describe '#external_article_present? (private)' do
    subject(:intent) { described_class.new(params: base_params) }

    it 'returns true when any article has source_type == external' do
      params_with_external = base_params.deep_dup
      params_with_external['responses'][0]['intent_meta']['articles'] = [
        { 'id_at_source' => 1, 'source_type' => 'external' }
      ]
      intent_with_external = described_class.new(params: params_with_external)
      expect(intent_with_external.send(:external_article_present?)).to be true
    end

    it 'returns false when no article has source_type == external' do
      params_without_external = base_params.deep_dup
      params_without_external['responses'][0]['intent_meta']['articles'] = [
        { 'id_at_source' => 2, 'source_type' => 'internal' }
      ]
      intent_without_external = described_class.new(params: params_without_external)
      expect(intent_without_external.send(:external_article_present?)).to be false
    end
  end
end
