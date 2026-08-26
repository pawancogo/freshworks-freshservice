# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ArticleReminder, type: :service do
  let(:account_id) { 9_001 }
  let(:article_id) { 42 }
  let(:user) { instance_double(User) }
  let(:article) { instance_double(Solution::Article, user: user) }
  let(:solution_articles) { instance_double(ActiveRecord::Relation) }
  let(:subscription) { instance_double('SubscriptionCache', suspended?: false) }
  let(:account) do
    instance_double(
      Account,
      subscription_from_cache: subscription,
      solution_articles: solution_articles
    ).tap { |a| allow(a).to receive(:make_current).and_return(a) }
  end

  before do
    allow(Sharding).to receive(:select_shard_of).with(account_id).and_yield
    allow(Account).to receive(:fetch_by_id).with(account_id).and_return(account)
    allow(solution_articles).to receive(:find).with(article_id).and_return(article)
  end

  describe '#initialize' do
    before { allow(article).to receive(:remind!) }

    it 'uses article_id when present' do
      expect(solution_articles).to receive(:find).with(99).and_return(article)
      described_class.new(params: { account_id: account_id, article_id: 99, id: article_id }).call
    end

    it 'falls back to id when article_id is blank' do
      expect(solution_articles).to receive(:find).with(article_id)
      described_class.new(params: { account_id: account_id, article_id: '', id: article_id }).call
    end
  end

  describe '#call' do
    context 'when account subscription is suspended' do
      let(:subscription) { instance_double('SubscriptionCache', suspended?: true) }

      it 'does not look up the article or process reminder' do
        expect(solution_articles).not_to receive(:find)
        described_class.new(params: { account_id: account_id, id: article_id }).call
      end
    end

    context 'when article has no user' do
      let(:article) { instance_double(Solution::Article, user: nil) }

      it 'does not process reminder' do
        expect(article).not_to receive(:remind!)
        expect(article).not_to receive(:send_reminder_email)
        described_class.new(params: { account_id: account_id, id: article_id }).call
      end
    end

    context 'when reminder_stage is blank or on_date' do
      it 'calls remind! when reminder_stage is missing' do
        expect(article).to receive(:remind!)
        described_class.new(params: { account_id: account_id, id: article_id }).call
      end

      it 'calls remind! when reminder_stage is on_date' do
        expect(article).to receive(:remind!)
        described_class.new(
          params: { account_id: account_id, id: article_id, reminder_stage: 'on_date' }
        ).call
      end
    end

    context 'when reminder_stage is an intermediate Kairos stage' do
      it 'sends email and schedules the next reminder for seven_days_before' do
        expect(article).to receive(:send_reminder_email)
        expect(article).to receive(:schedule_next_reminder).with('seven_days_before')
        described_class.new(
          params: { account_id: account_id, id: article_id, reminder_stage: 'seven_days_before' }
        ).call
      end

      it 'sends email and schedules the next reminder for three_days_before' do
        expect(article).to receive(:send_reminder_email)
        expect(article).to receive(:schedule_next_reminder).with('three_days_before')
        described_class.new(
          params: { account_id: account_id, id: article_id, reminder_stage: 'three_days_before' }
        ).call
      end
    end

    it 'loads account on the shard before touching the article' do
      expect(Sharding).to receive(:select_shard_of).with(account_id).ordered.and_yield
      expect(Account).to receive(:fetch_by_id).with(account_id).ordered.and_return(account)
      expect(solution_articles).to receive(:find).with(article_id).ordered.and_return(article)
      expect(article).to receive(:remind!)
      described_class.new(params: { account_id: account_id, id: article_id }).call
    end

    context 'when article id is passed as article_id' do
      let(:other_id) { 99 }

      before do
        allow(solution_articles).to receive(:find).with(other_id).and_return(article)
      end

      it 'prefers article_id over id' do
        expect(solution_articles).to receive(:find).with(other_id)
        expect(article).to receive(:remind!)
        described_class.new(
          params: { account_id: account_id, article_id: other_id, id: article_id }
        ).call
      end
    end
  end
end
