# frozen_string_literal: true

require 'rails_helper'
require_relative '../freddy_callback_handlers/solution_articles_params_helpers.rb'
RSpec.describe ServiceBot::Intents::SolutionArticles do
  include SolutionArticlesParamsHelpers
  include SolutionsHelper

  describe '#process' do
    context 'when impacted_by_acl' do
      it 'returns fewer than passed articles' do
        add_new_user(@account).make_current
        size = 2
        article_freddy_params = article_params(visibility: :agents, size: size)[:responses][0]
        expect(ServiceBot::Intents::SolutionArticles.new(article_freddy_params).process.length < size).to be(true)
      end
    end

    context 'when not impacted by acl' do
      it 'returns same number of items as passed article ids' do
        @agent.make_current
        size = 2
        article_freddy_params = article_params(visibility: :anyone, size: size)[:responses][0]
        expect(ServiceBot::Intents::SolutionArticles.new(article_freddy_params).process.length).to eq(size)
      end
    end
  end
end
