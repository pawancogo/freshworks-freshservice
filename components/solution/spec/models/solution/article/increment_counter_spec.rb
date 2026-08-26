# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Solution::Article::IncrementCounter do
  include SolutionsHelper
  include TicketHelper

  before_all do
    @account.features.open_solutions.create
    @user = create_dummy_customer
    @test_category = create_category( { name: "category #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}", is_default: false} )
    @test_folder1 = create_folder( { name: "folder1 #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}", visibility: 1,
      category_id: @test_category.id } )
    @test_article1 = create_article( { title: "article1 #{Faker::Name.name}", description: "#{Faker::Lorem.sentence(word_count: 3)}/r/n", folder_id: @test_folder1.id,
      status: 2, art_type: 1, user_id: "#{@agent.id}"  } )
  end

  describe '#hit' do
    context 'when user is an agent' do
      it 'should not update the views count of the article' do
        hits_count = @test_article1.reload.hits
        Sidekiq::Worker.clear_all
        @agent.make_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'hits', payload: nil}).call
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, hits: true})
        expect(@test_article1.reload.hits).to eq(hits_count)
      end
    end
    context 'when user is a requester' do
      it 'should update the views count of the article viewed' do
        hits_count = @test_article1.reload.hits
        Sidekiq::Worker.clear_all
        @user.make_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'hits', payload: nil}).call
        expect(@test_article1.reload.hits).to eq(hits_count + 1)
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, hits: true})
      end
    end
    context 'non-loggedin user' do
      it 'should update the views count of the article viewed' do
        hits_count = @test_article1.reload.hits
        Sidekiq::Worker.clear_all
        User.reset_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'hits', payload: nil}).call
        expect(@test_article1.reload.hits).to eq(hits_count + 1)
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, hits: true})
      end
    end
  end

  describe '#thumbs_up' do
    context 'when user is an agent' do
      it 'should not update the thumbs_up count of the article' do
        thumbs_up_count = @test_article1.reload.thumbs_up
        Sidekiq::Worker.clear_all
        @agent.make_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'thumbs_up', payload: nil}).call
        expect(@test_article1.reload.thumbs_up).to eq(thumbs_up_count)
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, thumbs_up: true})
      end
    end
    context 'when user is a requester' do
      it 'should update the thumbs_up count of the article viewed' do
        thumbs_up_count = @test_article1.reload.thumbs_up
        Sidekiq::Worker.clear_all
        @user.make_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'thumbs_up', payload: nil}).call
        expect(@test_article1.reload.thumbs_up).to eq(thumbs_up_count + 1)
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, thumbs_up: true})
      end
    end
    context 'non-loggedin user' do
      it 'should update the thumbs_up count of the article viewed' do
        thumbs_up_count = @test_article1.reload.thumbs_up
        Sidekiq::Worker.clear_all
        User.reset_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'thumbs_up', payload: nil}).call
        expect(@test_article1.reload.thumbs_up).to eq(thumbs_up_count + 1)
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, thumbs_up: true})
      end
    end
  end

  describe '#thumbs_down' do
    context 'when user is an agent' do
      it 'should not update the thumbs_down count of the article' do
        thumbs_down_count = @test_article1.reload.thumbs_down
        @agent.make_current
        Sidekiq::Worker.clear_all
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'thumbs_down', payload: nil}).call
        expect(@test_article1.reload.thumbs_down).to eq(thumbs_down_count)
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, thumbs_down: true})
      end
    end
    context 'when user is a requester' do
      it 'should update the thumbs_down count of the article viewed' do
        thumbs_down_count = @test_article1.reload.thumbs_down
        @user.make_current
        Sidekiq::Worker.clear_all
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'thumbs_down', payload: nil}).call
        expect(@test_article1.reload.thumbs_down).to eq(thumbs_down_count + 1)
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, thumbs_down: true})
      end
    end
    context 'non-loggedin user' do
      it 'should update the thumbs_down count of the article viewed' do
        thumbs_down_count = @test_article1.reload.thumbs_down
        Sidekiq::Worker.clear_all
        User.reset_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'thumbs_down', payload: nil}).call
        expect(@test_article1.reload.thumbs_down).to eq(thumbs_down_count + 1)
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, thumbs_down: true})
      end
    end
  end

  describe '#inserted_into_tickets' do
    it 'should update the inserted_into_tickets count of the article' do
      inserted_into_tickets = @test_article1.reload.inserted_into_tickets
      ticket = create_ticket
      Sidekiq::Worker.clear_all
      @agent.make_current
      Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'inserted_into_tickets', payload: {ticket_id: ticket.id}}).call
      expect(@test_article1.reload.inserted_into_tickets).to eq(inserted_into_tickets + 1)
      expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, inserted_into_tickets: ticket.id})
    end
  end

  describe '#feedback' do
    context 'when payload contains message and helpdesk_ticket_description' do
      it 'sends detailed feedback payload to central' do
        Sidekiq::Worker.clear_all
        @agent.make_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'feedback', payload: {message: %w[1 4], helpdesk_ticket_description: 'dummy'}}).call
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, feedback: { type: %w[need_more_information missing], description: 'dummy' }})
      end
    end
    context 'when payload is empty' do
      it 'sends minimal feedback payload to central' do
        Sidekiq::Worker.clear_all
        @agent.make_current
        Solution::Article::IncrementCounter.new(params: {article_id: @test_article1.id, column_name: 'feedback', payload: {}}).call
        expect(central_properties_v2[:central_properties]).to eq({id: @test_article1.id, feedback: { type: nil}})
      end
    end
  end

  private

  def central_properties_v2
    v2_params = FreshPipe.jobs.select { |x| x['args'][0]['version'] == 2 }
    v2_params.each { |x| x.deep_symbolize_keys! }
    v2_params.select { |x| x[:args][0][:params][:class_name] == 'Solution::Article' }.first[:args][0][:params]
  end
end
