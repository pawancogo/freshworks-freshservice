require 'spec_helper'

RSpec.describe Support::Solutions::ArticlesController do
  include TicketHelper
  include SolutionsHelper

  setup :activate_authlogic

  before(:each) do
    @account.features.open_solutions.create
  end

  it "should redirect to support home if index is hit" do
    user = create_dummy_customer
    log_in(user)
    article = quick_create_article
    get :index, params: { category_id: article.category_id, folder_id: article.folder_id, id: article.id }
    response.should redirect_to("#{support_solutions_path}")
  end

  describe '#show' do
    it 'redirects to support solutions home if folder is visibile only to agents' do
      user = create_dummy_customer
      article = create_article(status: 2, folder_id: create_folder(category_id: create_category.id, visibility: 3).id)
      log_in(user)
      get 'show', params: { id: article.id }
      response.should redirect_to(support_solutions_path)
    end

    context 'when any special characters are given in the article title or description' do
      it 'should show a published article to user' do
        user = create_dummy_customer
        article = create_article(title: 'hello    ..>', description: 'description with < and > and space   ..', status: 2, folder_id: create_folder(category_id: create_category.id).id, art_type: 1, source: 1)
        log_in(user)
        get :show, params: { id: article.id }
        escaped_title = CGI.escapeHTML(article.title)
        expect(response.body).to include(escaped_title)
      end
    end

    context 'loggedin user is requester' do
      context 'when json request' do
        it 'sends the article json in response' do
          user = create_dummy_customer
          article = quick_create_article
          log_in(user)
          get :show, params: { id: article.id }, format: :json
          article_view_response = Solution::ArticleBlueprint.render_as_json(article, view: :support_show)
          expect(JSON.parse(response.body)).to eql(article_view_response)
        end
      end

      it 'should show a published article to user' do
        user = create_dummy_customer
        article = quick_create_article
        log_in(user)
        get :show, params: { id: article.id }
        expect(response.body).to match(/#{article.id}/)
      end

      it 'should not show a draft article to user' do
        user = create_dummy_customer
        article = create_article(status: 1, folder_id: create_folder(category_id: create_category.id).id)
        log_in(user)
        get :show, params: { id: article.id }
        expect(response.code).to eql('404')
      end

      it 'should create ticket, add watcher and update article_tickets while submitting feedback form for logged in users' do
        user = create_dummy_customer
        article = quick_create_article
        log_in(user)
        description = Faker::Lorem.paragraph
        random_message = rand(4) + 1
        post :create_ticket, params: { id: article.id,
          helpdesk_ticket_description: "#{description}",
          message: [random_message] }
        response.code.should be_eql('200')
        ticket = @account.tickets.find_by(subject: "Article Feedback - #{article.title}")
        ticket.description.include? description
        ticket.description.include? I18n.t("solution.feedback_message_#{random_message}")
        ArticleTicket.where({ article_id: article.id }).map(&:ticket_id).should include ticket.id
        ArticleTicket.find_by(ticket_id: ticket).article_id.should eql article.id
        ticket.subscriptions.find_by(user_id: article.user_id).should_not be_nil
      end
    end
  end

  describe '#hit' do
    context 'when user is an agent' do
      it 'should call the increment_counter worker' do
        log_in(@agent)
        article = quick_create_article
        Sidekiq::Worker.clear_all
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        get :hit, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('hits')
        expect(args['current_user_id']).to eq(@agent.id)
      end
    end
    context 'when user is a requester' do
      it 'should call the increment_counter worker' do
        user = create_dummy_customer
        log_in(user)
        article = quick_create_article
        Sidekiq::Worker.clear_all
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        get :hit, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('hits')
        expect(args['current_user_id']).to eq(user.id)
      end
    end
    context 'non-loggedin user' do
      it 'should call the increment_counter worker' do
        User.reset_current
        article = quick_create_article
        Sidekiq::Worker.clear_all
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        get :hit, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('hits')
        expect(args['current_user_id']).to eq(nil)
      end
    end
  end

  describe '#thumbs_up' do
    context 'when user is an agent' do
      it 'calls the increment_counter worker' do
        log_in(@agent)
        article = quick_create_article
        Sidekiq::Worker.clear_all
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        post :thumbs_up, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('thumbs_up')
        expect(args['current_user_id']).to eq(@agent.id)
      end
      it 'should not edit the Last Modified User of the article' do
        article = quick_create_article
        last_modified_user = article.modified_by
        post :thumbs_up, params: { id: article.id }
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('thumbs_up')
        expect(article.last_modified_user).to eq(last_modified_user)
      end
    end
    context 'when user is a requester' do
      it 'calls the increment_counter worker' do
        user = create_dummy_customer
        log_in(user)
        article = quick_create_article
        Sidekiq::Worker.clear_all
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        post :thumbs_up, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('thumbs_up')
        expect(args['current_user_id']).to eq(user.id)
        user.destroy
      end
      it "stores user's vote in votes table" do
        article = quick_create_article
        user = create_dummy_customer
        log_in(user)
        allow_any_instance_of(Vote).to receive(:new_record?).and_return(true)
        put :thumbs_up, params: { id: article.id }
        article.reload
        vote = article.votes.find_by(user_id: user.id)
        vote.should be_an_instance_of(Vote)
        vote.voteable_id.should eql article.id
        vote.voteable_type.should eql 'Solution::Article'
        vote.vote.should eql true
        response.code.should be_eql('200')
        user.destroy
      end
      it "calls toggle increment when user's vote in changed" do
        article = quick_create_article
        user = create_dummy_customer
        log_in(user)
        put :thumbs_up, params: { id: article.id }
        allow_any_instance_of(Vote).to receive(:new_record?).and_return(false)
        allow_any_instance_of(Vote).to receive(:vote_changed?).and_return(true)
        put :thumbs_down, params: { id: article.id }
        article.reload
        vote = article.votes.find_by(user_id: user.id)
        vote.should be_an_instance_of(Vote)
        vote.voteable_id.should eql article.id
        vote.voteable_type.should eql 'Solution::Article'
        vote.vote.should eql false
        response.code.should be_eql('204')
        user.destroy
      end
    end
    context 'non-loggedin user' do
      it 'should call the increment_counter worker' do
        User.reset_current
        article = quick_create_article
        Sidekiq::Worker.clear_all
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        post :thumbs_up, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('thumbs_up')
        expect(args['current_user_id']).to eq(nil)
      end
    end
  end

  describe '#thumbs_down' do
    context 'when user is an agent' do
      it 'calls the increment_counter worker' do
        log_in(@agent)
        article = quick_create_article
        Sidekiq::Worker.clear_all
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        post :thumbs_down, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('thumbs_down')
        expect(args['current_user_id']).to eq(@agent.id)
      end
      it 'should not edit the Last Modified User of the article' do
        article = quick_create_article
        last_modified_user = article.modified_by
        post :thumbs_down, params: { id: article.id }
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('thumbs_down')
        expect(article.last_modified_user).to eq(last_modified_user)
      end
    end
    context 'when user is a requester' do
      it 'calls the increment_counter worker' do
        user = create_dummy_customer
        log_in(user)
        article = quick_create_article
        Sidekiq::Worker.clear_all
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        post :thumbs_down, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('thumbs_down')
        expect(args['current_user_id']).to eq(user.id)
        user.destroy
      end
      it "stores user's vote in votes table" do
        article = quick_create_article
        user = create_dummy_customer
        log_in(user)
        put :thumbs_down, params: { id: article.id }
        article.reload
        vote = article.votes.find_by(user_id: user.id)
        vote.should be_an_instance_of(Vote)
        vote.voteable_id.should eql article.id
        vote.voteable_type.should eql 'Solution::Article'
        vote.vote.should eql false
        response.code.should be_eql('204')
        user.destroy
      end
    end
    context 'non-loggedin user' do
      it 'should call the increment_counter worker' do
        User.reset_current
        article = quick_create_article
        increment_counter = Solution::Article::IncrementCountWorker.jobs.count
        post :thumbs_down, params: { id: article.id }
        expect(increment_counter + 1). to eq(Solution::Article::IncrementCountWorker.jobs.count)
        args = Solution::Article::IncrementCountWorker.jobs[0]['args'][0]
        expect(args['column_name']).to eq('thumbs_down')
        expect(args['current_user_id']).to eq(nil)
      end
    end
  end

  describe '#feedback' do
    context 'loggedin user' do
      it 'render feedback form' do
        user = create_dummy_customer
        article = quick_create_article
        log_in(user)
        get :feedback_form, params: { id: article.id }
        expect(response.body).to include('form-portal')
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end
    end

    context 'non-loggedin user' do
      it 'render feedback form' do
        User.reset_current
        article = quick_create_article
        get :feedback_form, params: { id: article.id }
        expect(response.body).to include('form-portal')
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
      end

      it 'creates ticket and update article_tickets while submitting feedback form' do
        test_article = quick_create_article
        description = Faker::Lorem.paragraph
        random_message = rand(4) + 1
        post :create_ticket, params: { id: test_article.id, helpdesk_ticket: { email: Faker::Internet.email },
          helpdesk_ticket_description: description, message: [random_message] }
        ticket = @account.tickets.find_by(subject: "Article Feedback - #{test_article.title}")
        expect(ticket.description).to match(/#{description}/)
        expect(ticket.description).to match(/#{I18n.t("solution.feedback_message_#{random_message}")}/)
        expect(ArticleTicket.find_by(ticket_id: ticket).article_id).to eq(test_article.id)
        expect(ArticleTicket.where({ article_id: test_article.id }).map(&:ticket_id)).to eq([ticket.id])
      end

      it 'returns successfully but doesnt create ticket as "can_create_ticket" fails and returns false' do
        test_article = quick_create_article
        allow_any_instance_of(Support::Solutions::ArticlesController).to receive(:can_create_ticket?).and_return(false)
        post :create_ticket, params: { id: test_article.id,
          helpdesk_ticket: { email: Faker::Internet.email },
          helpdesk_ticket_description: Faker::Lorem.paragraph,
          message: [rand(4) + 1] }
        ticket = @account.tickets.find_by(subject: "Article Feedback - #{test_article.title}")
        expect(ticket).to be_nil
        expect(response).to have_http_status(:ok)
        allow_any_instance_of(Support::Solutions::ArticlesController).to receive(:can_create_ticket?).and_return(false)
      end

      it 'should not create ticket while submitting feedback form for users with invalid email' do
        test_article = quick_create_article
        user_count = @account.users.count
        ticket_count = test_article.article_ticket.count
        post :create_ticket, params: { id: test_article.id,
          helpdesk_ticket: { email: 'example@example' },
          helpdesk_ticket_description: Faker::Lorem.paragraph,
          message: [1] }
        response.code.should be_eql('200')
        @account.users.count.should eql user_count
        test_article.article_ticket.count.should eql ticket_count
      end
    end
  end

  describe '#ml' do
    it 'enqueue job in sidekiq for upvote via ml and should close ticket' do
      user = create_dummy_customer
      test_ticket = create_ticket({requester_id: user.id})
      article1 = quick_create_article
      article2 = quick_create_article
      article3 = quick_create_article
      Sidekiq::Worker.clear_all
      jwt_token = JWT.encode({user_id: user.id, ticket_id: test_ticket.display_id, article_id: article3.id.to_s, articles:[article1.id.to_s, article2.id.to_s, article3.id.to_s] , consumer: ArticleTicket::SUPPORTED_TYPES[:ml]}, Helpdesk::SECRET_2)
      log_in(user)
      put :thumbs_up, params: {id: article3.id, jwt: jwt_token}
      Sidekiq::Worker.jobs.select do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[1]['args'][0]
          target = job['target']
          operation = job['operation']
          params = job['params']
          target.should be_eql('solution_article_vote')
          operation.should be_eql('update')
          params['vote'].should be_eql(1)
          params['id'].should be_eql(article3.id)
          params['folder_id'].should be_eql(article3.folder_id)
          params['ticket_id'].should be_eql(test_ticket.id)
          params['category_id'].should be_eql(article3.folder.category_id)
        end
      end
      test_ticket.reload
      test_ticket.status.should be_eql(5)
    end

    it 'enqueue job in sidekiq for downvote via ml' do
      user = create_dummy_customer
      article1 = quick_create_article
      article2 = quick_create_article
      article3 = quick_create_article
      log_in(user)
      test_ticket = create_ticket({requester_id: user.id})
      Sidekiq::Worker.clear_all
      jwt_token = JWT.encode({user_id: user.id, ticket_id: test_ticket.display_id, article_id: article3.id.to_s, articles:[article1.id.to_s, article2.id.to_s, article3.id.to_s] , consumer: ArticleTicket::SUPPORTED_TYPES[:ml]}, Helpdesk::SECRET_2)
      description = Faker::Lorem.paragraph
      random_message = rand(4) + 1
      post :create_ticket, params: { id: article3.id, helpdesk_ticket_description: "#{description}", message: [random_message], jwt: jwt_token }
      article3.reload
      Sidekiq::Worker.jobs.select do |process_id, thread_id|
        if process_id == FreshPipe
          job = thread_id[0]['args'][0]
          target = job['target']
          operation = job['operation']
          params = job['params']
          target.should be_eql('solution_article_vote')
          operation.should be_eql('update')
          params['vote'].should be_eql(0)
          params['id'].should be_eql(article3.id)
          params['folder_id'].should be_eql(article3.folder_id)
          params['ticket_id'].should be_eql(test_ticket.id)
          params['category_id'].should be_eql(article3.folder.category_id)
        end
      end
    end
  end
end
