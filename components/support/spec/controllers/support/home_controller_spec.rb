require 'spec_helper'

describe Support::HomeController do
  include TicketHelper
  include SolutionsHelper
  include Itil::ApprovalHelper

  setup :activate_authlogic

  before(:each) do
    @user = create_dummy_customer
    now = "#{Time.now.to_f}"
    @test_category = create_category( {:name => "category - #{now}", :description => "new category", :is_default => false} )
    @test_folder1 = create_folder( {:name => "folder1 - #{now}", :description => "new folder", :visibility => 1,
      :category_id => @test_category.id } )
    @test_folder2 = create_folder( {:name => "folder2 visible to agents - #{now}", :description => "new folder", :visibility => 3,
      :category_id => @test_category.id } )
    @test_folder3 = create_folder( {:name => "folder3 visible to logged in customers - #{now}", :description => "new folder", :visibility => 2,
      :category_id => @test_category.id } )
    @test_article2 = create_article( {:title => "article2 with status as draft - #{now}", :description => "new test article", :folder_id => @test_folder1.id, 
      :status => "1", :art_type => "1", :user_id => @agent_id } )
    @test_article3 = create_article( {:title => "article3 #{now}", :description => "new test article", :folder_id => @test_folder2.id, 
      :status => "1", :art_type => "1", :user_id => @agent_id } )
  end

  before(:each) do
    @account.features.open_solutions.create
  end

  describe 'GET #index' do
    context 'when logged out' do
      it 'sets the flash notice and portal page' do
        get :index, params: { logged_out: true }
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(I18n.t(:'flash.general.logged_out'))
      end
    end
  end

  # it "should show folder1 without logging in" do
  #   get 'index'
  #   response.body.should =~ /folder1/
  # end

  # it "should not show folder3 without logging in" do
  #   @account.features.open_solutions.destroy
  #   get 'index'
  #   response.body.should_not =~ /folder3 visible to logged in customers/
  # end

  # it "should not show folder2 without logging in" do
  #   @account.features.open_solutions.destroy
  #   get 'index'
  #   response.body.should_not =~ /folder2 visible to agents/
  # end

  # it "should not show solutions" do
  #   @account.features.open_solutions.destroy
  #   get 'index'
  #   response.body.should_not =~ /Solutions/
  # end

  # it "should show category" do
  #   log_in(@user)
  #   get 'index'
  #   response.body.should =~ /category/
  # end

  # it "should show folder" do
  #   log_in(@user)
  #   get 'index'
  #   response.body.should =~ /folder1/
  # end

  # it "should show folder visible to logged in customers" do
  #   log_in(@user)
  #   get 'index'
  #   response.body.should =~ /folder3 visible to logged in customers/
  # end

  # it "should not show folder visible to agents" do
  #   log_in(@user)
  #   get 'index'
  #   response.body.should_not =~ /folder2 visible to agents/
  # end

  it "should not show article with status as draft" do
    log_in(@user)
    get 'index'
    response.body.should_not =~ /article2 with status as draft/
  end

  #-------------------------------------------------------------

  context 'When User Agent is Hybrid' do
    it 'renders mobile theme' do
      request.user_agent = "Chrome/30.0.0.0 Mobile/Freshservice_Hybrid_Web"
      get 'index'
      expect(response).to render_template 'support'
      expect(response.body).to include('<link href="/mobile/theme.css?v=')
    end
  end

  context "without logging in" do

      it "agent_visibility article" do 
        get 'index'
        response.body.should_not =~ /article3/
      end

      it "without open_solutions and signup link feature" do
        # destroying the feature does not delete the feature from db for this case
        # so stubbing the method to maintain the behaviour
        allow_any_instance_of(Support::HomeController).to receive(:allowed_in_portal?).and_return(false)
        get 'index'
        response.should redirect_to '/support/login'
      end

      it "multi portal check without signup link feature" do
        allow_any_instance_of(Portal).to receive(:main_portal).and_return(false)
        allow_any_instance_of(Portal).to receive(:solution_categories).and_return([])
        allow_any_instance_of(Portal).to receive(:forum_categories).and_return([])
        @account.features.signup_link.destroy
        @account.reload
        @account.reset_feature_from_cache_variable
        get 'index'
        response.should redirect_to '/support/login'
      end

      it "with signup link feature" do
        @account.features.signup_link.create
        @account.reload
        @account.reset_feature_from_cache_variable
        get 'index'
        expect(response).to render_template 'support'
        response.should_not redirect_to support_login_path
      end

      it "multi portal check with signup link feature" do
        allow_any_instance_of(Portal).to receive(:main_portal).and_return(false)
        allow_any_instance_of(Portal).to receive(:solution_categories).and_return([])
        allow_any_instance_of(Portal).to receive(:forum_categories).and_return([])
        @account.features.signup_link.create
        @account.reload
        @account.reset_feature_from_cache_variable
        get 'index'
        expect(response).to render_template 'support'
        response.should_not redirect_to support_login_path
      end

  end

  context "on logging in" do

    before(:each) do 
      log_in(@user)
    end

      it "agent_visibility article" do 
        get 'index'
        response.body.should_not =~ /article3/
      end

      it "multi portal check" do
          allow_any_instance_of(Portal).to receive(:main_portal).and_return(false)
          allow_any_instance_of(Portal).to receive(:solution_categories).and_return([])
          allow_any_instance_of(Portal).to receive(:forum_categories).and_return([])
          get 'index'
          response.should redirect_to '/support/tickets'
      end

      it "should list pending approvals" do
        sr = create_ticket(:ticket_type => 'Service Request')
        create_service_request_approval(approvable: sr, member_id: @user.id)
        log_in(@user)
        allow_any_instance_of(User).to receive(:current).and_return(@user)
        get 'index'
        response.body.should =~ /#{sr.subject}/
      end
  end

  context 'when any special characters are given in the article title or description' do
    it 'responds with same special characters' do
      log_in(@user)
      article = create_article(title: 'hello    ..>', description: 'description with < and > and space   ..', status: 2, folder_id: @test_folder1.id, art_type: 1, source: 1)
      get 'index'
      escaped_title = CGI.escapeHTML(article.title)
      expect(response.body).to include(escaped_title)
    end
  end
  describe 'GET #day_pass' do
    before_all do
      @agent = add_test_agent(@account, occasional: true, role: Role.find_by(name: 'Account Admin').id)
      log_in(@agent)
      @agent.make_current
    end
    context 'when day_pass_revamp flag is enabled' do
      it 'when subscription is trial, render 200 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(true)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 200
        expect(response.body).to eq({success: true}.to_json)
      end
      it 'when agent is full time agent, render 200 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(false)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 200
        expect(response.body).to eq({success: true}.to_json)
      end
      it 'when day pass is already granted, render 200 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(true)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 200
        expect(response.body).to eq({success: true}.to_json)
      end
      it 'when day pass is not available, render 403 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
        allow_any_instance_of(AuthenticationSystem).to receive(:public_or_mobile_api?).and_return(false)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 403
        expect(response.body).to eq({success: false}.to_json)
        expect(session[:day_pass_not_available]).to eq true
      end
      it 'when day pass is available but not granted, render 403 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:occasional_agent?).and_return(true)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(true)
        allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
        allow_any_instance_of(AuthenticationSystem).to receive(:public_or_mobile_api?).and_return(false)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 403
        expect(response.body).to eq({success: false}.to_json)
        expect(session[:day_pass_redirect_url]).to eq request.fullpath
      end
      it 'when day pass is granted, render 200 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(true)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 200
        expect(response.body).to eq({success: true}.to_json)
      end
      it 'when day pass is not granted, render 403 response' do
        allow_any_instance_of(AuthenticationSystem).to receive(:current_user).and_return(@agent)
        allow_any_instance_of(Subscription).to receive(:trial?).and_return(false)
        allow_any_instance_of(User).to receive(:day_pass_granted_on).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:are_passes_available?).and_return(false)
        allow_any_instance_of(DayPassConfig).to receive(:grant_day_pass).and_return(false)
        get 'day_pass', format: 'json'
        expect(response.status).to eq 403
        expect(response.body).to eq({success: false}.to_json)
      end
    end
  end
end
