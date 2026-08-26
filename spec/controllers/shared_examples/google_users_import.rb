shared_examples_for :google_users_import do 
  before_all do
    @account.update_attribute(:google_domain,"freshbugs.com")
  end

  after(:all) do 
    @account.update_attribute(:google_domain, nil) 
  end

  describe "GET #get_authentication" do 
    it 'redirects to google accounts' do 
      callback = Integrations::OauthHelper::get_oauth_keys["google_login"]["callback"]
      url = "https://accounts.google.com/o/oauth2/auth?response_type=code&client_id=1070538259108-pr83nhtq2nloovh5e6u808j44g77mv37.apps.googleusercontent.com&redirect_uri=#{callback}&scope=email+profile+https://www.googleapis.com/auth/admin.directory.user.readonly&state=mode%3D2"
      get :get_authentication
      response.should redirect_to url
    end
  end

  describe "POST #import_users" do 
    it 'imports users' do 
      name = Faker::Lorem.words(number: 1).join
      email = Faker::Internet.email(name: name[0])
      Sidekiq::Testing.inline! do
        post :import_users, params: { user: [{ name: name, email: email }] }
      end
      flash[:notice].should eql I18n.t('google_import.started')
      @account.user_emails.user_for_email(email).should_not be nil
      if import 
        response.should redirect_to itil_requesters_path
      else
        response.should redirect_to helpdesk_formatted_dashboard_path
      end
    end
  end

  describe "GET #index" do 
    @access_token = {
        "token" => "dummytoken",
        "expires_at"=>1448451992, 
        "expires"=>true 
    }

    before_all do
      @rediskey = Itil::RedisKeys::GOOGLE_OAUTH_TOKEN % { :domain_name => @account.google_domain }
      set_others_redis_key(@redis_key, @access_token)
    end

    after(:all) do 
      remove_others_redis_key(@redis_key)
    end

    it 'fetches list of emails' do
      @account.requester_import&.destroy
      get :index
      if import
        response.should render_template "itil/google_users_import/index"
      else
        response.should render_template "itil/google_user_getting_started/index"
      end
    end

    it 'fetches list of emails with error response' do
      @account.requester_import&.destroy
      response = Faraday::Response.new
      allow(response).to receive(:body).and_return("{\"error\": {\"errors\" : [ { \"message\" : \"some error occured\"}] }}")
      result = Google::APIClient::Result.new(nil, response)
      allow_any_instance_of(Google::APIClient).to receive(:execute).and_return(result)
      get :index
      if import
        response.should render_template "itil/google_users_import/index"
      else
        response.should render_template "itil/google_user_getting_started/index"
      end
      assigns(:user_emails).empty?.should be_eql(true)
    end 

    it 'fetches list of emails with valid users' do
      @account.requester_import&.destroy
      response = Faraday::Response.new
      allow(response).to receive(:body).and_return("{ \"error\": false, \"users\" : [{\"name\" : {\"fullName\" : \"admin\"}, \"emails\" : [ {\"address\" : \"admin\@freshservice.com\"} ] }] }")
      result = Google::APIClient::Result.new(nil, response)
      allow_any_instance_of(Google::APIClient).to receive(:execute).and_return(result)
      get :index
      if import
        response.should render_template "itil/google_users_import/index"
      else
        response.should render_template "itil/google_user_getting_started/index"
      end
      assigns(:user_emails)["admin@freshservice.com"].should eql "admin"
    end 
  end
end