# frozen_string_literal: true
require 'rails_helper'
RSpec.describe Articles::ApiSearch, type: :unit do
  describe '#call' do
    let(:api_search) { described_class.new(params: { search_term: 'test search' }, user: @agent) }
    let(:articles) { [instance_double('Solution::Article')] }

    before do
      @agent.make_current
      allow(Solution::Article).to receive(:search).and_return(articles)
      allow(Solution::ArticleBlueprint).to receive(:render_as_hash).and_return({ articles: articles })
      allow(ListMetaBuilder).to receive(:new).and_return({})
    end

    context 'when private_api call' do
      it 'renders articles with private_api view' do
        allow(Current).to receive(:private_api?).and_return(true)
        api_search.call
        expect(Solution::ArticleBlueprint).to have_received(:render_as_hash)
          .with(articles, view: :private_api, root: :articles, meta: {})
      end
    end

    context 'when not private api call' do
      it 'renders articles with public_api view' do
        allow(Current).to receive(:private_api?).and_return(false)
        api_search.call
        expect(Solution::ArticleBlueprint).to have_received(:render_as_hash)
          .with(articles, view: :public_api, root: :articles, meta: {})
      end
    end
  end
end
