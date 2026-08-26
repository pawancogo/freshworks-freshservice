# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ArticleNudge do
  include SolutionsHelper
  before do
    @account = @account.make_current
    @user = User.first.make_current
    @test_category = create_category( {name: 'Test category', description: 'Test category desc'} )
    @folder = create_folder( {name: 'Test Folder', description: 'Test folder desc', visibility: Solution::Constants::VISIBILITY_KEYS_BY_TOKEN[:everyone], category_id: @test_category.id } )
  end

  describe '#nudge_sa_generator?' do
    context 'when manually generated articles exist and no generated articles' do
      it 'returns true' do
        create_article(title: 'Test manual article', folder_id: @folder.id, description: 'new test article', status: :published, art_type: :permanent, source: 1)
        expect(ArticleNudge.new.nudge_sa_generator?).to eq(true)
      end
    end
    context 'when no manually generated articles and no generated articles' do
      it 'returns false' do
        @account.solution_articles.delete_all
        expect(ArticleNudge.new.nudge_sa_generator?).to eq(false)
      end
    end
  end

  describe '#manually_generated_articles' do
    it 'returns only manually created solution articles' do
      @account.solution_articles.delete_all
      manual_article = create_article(title: 'Test manual article', folder_id: @folder.id, description: 'new test article', status: :published, art_type: :permanent, source: 1)
      generated_article = create_article(title: 'Test ai generated article', folder_id: @folder.id, description: 'new test article', status: :published, art_type: :permanent, source: 2)
      response = ArticleNudge.new.manually_generated_articles
      expect(response.ids).to match_array([manual_article.id])
      expect(response.ids).not_to include(generated_article.id)
    end
  end
end
