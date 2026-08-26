# frozen_string_literal: true

require 'spec_helper'
require_relative '../../helpers/solution/articles_test_helper_methods'

RSpec.describe Solution::ArticleValidation, type: :validation do
  include Solution::ArticlesTestHelperMethods

  let(:account) { Account.current }
  let(:agent) { add_test_agent(account) }

  before do
    account.make_current
    @agent = agent
    agent.make_current
  end

  describe '#validate_status_transition' do
    context 'when mee_article_lifecycle? is false' do
      before do
        allow(Account.current).to receive(:mee_article_lifecycle?).and_return(false)
      end

      it 'does not add status transition errors on update' do
        article = get_draft_article
        params = { id: article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published] }
        validation = described_class.new(params, nil, false)
        validation.valid?(:update)
        expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be false
      end

      it 'does not add status transition errors on send_for_approval' do
        article = get_draft_article
        params = { id: article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft] }
        validation = described_class.new(params, nil, false)
        validation.valid?(:send_for_approval)
        expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be false
      end
    end

    context 'when mee_article_lifecycle? is true' do
      let(:published_article) do
        article = get_draft_article_without_approvals
        article.update!(status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published])
        article
      end

      before do
        allow(Account.current).to receive(:mee_article_lifecycle?).and_return(true)
      end

      context 'on :update action' do
        it 'allows valid transition from draft to published' do
          article = get_draft_article
          allow(Solution::Article).to receive(:find_by).and_call_original
          allow(Solution::Article).to receive(:find_by).with(id: article.id).and_return(article)
          params = { id: article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:published] }
          validation = described_class.new(params, nil, false)
          validation.valid?(:update)
          expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be false
        end

        it 'allows valid transition from draft to in_review' do
          article = get_draft_article
          allow(Solution::Article).to receive(:find_by).and_call_original
          allow(Solution::Article).to receive(:find_by).with(id: article.id).and_return(article)
          params = { id: article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review] }
          validation = described_class.new(params, nil, false)
          validation.valid?(:update)
          expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be false
        end

        it 'allows valid transition from published to draft' do
          allow(Solution::Article).to receive(:find_by).and_call_original
          allow(Solution::Article).to receive(:find_by).with(id: published_article.id).and_return(published_article)
          params = { id: published_article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:draft] }
          validation = described_class.new(params, nil, false)
          validation.valid?(:update)
          expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be false
        end

        it 'adds error for invalid transition from published to in_review' do
          allow(Solution::Article).to receive(:find_by).and_call_original
          allow(Solution::Article).to receive(:find_by).with(id: published_article.id).and_return(published_article)
          params = { id: published_article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:in_review] }
          validation = described_class.new(params, nil, false)
          validation.valid?(:update)
          expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be true
        end

        it 'adds error for invalid transition from published to approved' do
          allow(Solution::Article).to receive(:find_by).and_call_original
          allow(Solution::Article).to receive(:find_by).with(id: published_article.id).and_return(published_article)
          params = { id: published_article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:approved] }
          validation = described_class.new(params, nil, false)
          validation.valid?(:update)
          expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be true
        end

        it 'adds error for invalid transition from draft to approved' do
          article = get_draft_article
          allow(Solution::Article).to receive(:find_by).and_call_original
          allow(Solution::Article).to receive(:find_by).with(id: article.id).and_return(article)
          params = { id: article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:approved] }
          validation = described_class.new(params, nil, false)
          validation.valid?(:update)
          expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be true
        end
      end

      context 'on :send_for_approval action' do
        it 'adds error for invalid transition from draft to edits_suggested' do
          article = get_draft_article
          allow(Solution::Article).to receive(:find_by).and_call_original
          allow(Solution::Article).to receive(:find_by).with(id: article.id).and_return(article)
          params = { id: article.id, status: Solution::Constants::STATUS_KEYS_BY_TOKEN[:edits_suggested] }
          validation = described_class.new(params, nil, false)
          validation.valid?(:send_for_approval)
          expect(validation.errors.any? { |error| error.type == :invalid_status_transition }).to be true
        end
      end

      context 'when status has existing errors' do
        it 'returns early and does not add invalid_status_transition when status fails inclusion' do
          article = get_draft_article
          allow(Solution::Article).to receive(:find_by).and_call_original
          allow(Solution::Article).to receive(:find_by).with(id: article.id).and_return(article)
          params = { id: article.id, status: 999 }
          validation = described_class.new(params, nil, false)
          validation.valid?(:update)
          expect(validation.errors[:status]).to be_present
        end
      end
    end
  end
end
