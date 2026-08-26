# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../support/solutions_helper.rb'

describe Search::V2::SolutionsController do
  setup :activate_authlogic
  include TicketHelper
  include SolutionsHelper

  before(:each) do
    log_in(@agent)

    @search_ticket = create_ticket

    @solution_category = create_category( {name: unique_solution_category_name('search_v2_sol'), description: "#{Faker::Lorem.sentence(word_count: 3)}",
    is_default: false} )

    @solution_folder = create_folder( { name: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}",
    visibility: 1, category_id: @solution_category.id } )

    @test_article = create_article( { title: "#{Faker::Lorem.sentence(word_count: 3)}", description: "#{Faker::Lorem.sentence(word_count: 3)}",
      folder_id: @solution_folder.id, user_id: @agent.id, status: '2', art_type: '1' } )

    stub_request(:post, %r(/\/query/))
         .to_return(status: 200, body: "{\"total\":1,\"results\":[{\"id\":#{@test_article.id},\"document\":\"article\"}]}", headers: {})
  end

  context 'when KBase multilingual is enabled' do

    before(:each) do
      enable_kbase_multilingual_feature
    end

    after(:each) do
      remove_supported_languages
    end

    it 'should display language dropdown' do
      get :related_solutions_list, params: { ticket: @search_ticket.id, tkt_display_id: @search_ticket.display_id }
      response.should render_template(partial: 'search/solutions/_solution_list')
      response.body.should =~ /class=\"language-search-wrapper\">/
    end
  end
end
