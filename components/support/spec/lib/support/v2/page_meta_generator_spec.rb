# frozen_string_literal: true

require 'spec_helper'
RSpec.describe Support::V2::PageMetaGenerator do
  include SolutionsHelper

  class PageMetaGeneratorTest
    attr_accessor :controller_path, :action, :params, :article
    include Support::V2::PageMetaGenerator
    def initialize(controller_path:, action:, params: {}, article: nil)
      @params = ActionController::Parameters.new(params)
      @controller_path = controller_path
      @action = action
      @article = article
    end
  end

  describe '#page_title' do
    context 'when the controller is support/v2/solutions/articles' do
      context 'when the action is show' do
        it 'returns the show page title' do
          article = quick_create_article
          page_meta_generator = PageMetaGeneratorTest.new(controller_path: 'support/v2/solutions/articles', action: :show, params: { id: article.id }, article: article)
          expect(page_meta_generator.send(:page_title, :ok)).to eq(article.title)
        end
      end
      context 'when the action is popular' do
        it 'returns default page_title i.e Support' do
          page_meta_generator = PageMetaGeneratorTest.new(controller_path: 'support/v2/solutions/articles', action: :popular)
          expect(page_meta_generator.send(:page_title, :ok)).to eq('Support')
        end
      end
    end
  end
end
