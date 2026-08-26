require 'spec_helper'

describe GoogleSignupController do
  include MemcacheKeys

  setup :activate_authlogic

  before(:each) do
    log_in(@agent)
  end

  after(:each) do
    @account.make_current
  end

  it "should redirect to error page if domain is invalid" do
    allow_any_instance_of(GoogleSignupController).to receive(:full_domain).and_return(Faker::Internet.domain_word)
    get :associate_local_to_google
    response.body.should =~ /Maybe this is still fresh/
  end

  it "should redirect to error page if domain is invalid" do
    get :associate_local_to_google, params: {:user => {:name => @agent.name,
                                              :email => @agent.email,
                                              :uid => "12345678"},
                                     :account => {:google_domain => "",
                                                 :sub_domain => ""}
                                    }
    response.body.should =~ /Maybe this is still fresh/
  end

  it "should redirect to signup page" do
    allow(Account).to receive(:current).and_return(account)
    allow_any_instance_of(GoogleSignupController).to receive(:full_domain).and_return(@account.full_domain)
    get :associate_google_account, params: {:user => {:name => @agent.name,
                                              :email => @agent.email,
                                              :uid => "12345678"},
                                     :account => {:google_domain => "freshgenie.com",
                                                 :sub_domain => "test"}
                                    }
  end

  it "should redirect to associate google page if email is invalid" do
    allow(Account).to receive(:current).and_return(@account)
    allow_any_instance_of(GoogleSignupController).to receive(:full_domain).and_return(@account.full_domain)
    get :associate_google_account, params: {:user => {:name => @agent.name,
                                              :email => Faker::Internet.email,
                                              :uid => "12345678"},
                                     :account => {:google_domain => "freshgenie.com",
                                                 :sub_domain => "test"}
                                    }
    response.should render_template 'google_signup/associate_google'
  end

  it "should redirect to associate google if association is not present" do
    allow_any_instance_of(GoogleSignupController).to receive(:full_domain).and_return(@account.full_domain)
    get :associate_local_to_google, params: {:user => {:name => @agent.name,
                                              :email => @agent.email,
                                              :uid => "12345678"},
                                     :account => {:google_domain => "freshgenie.com",
                                                 :sub_domain => "test"}
                                    }
    response.should render_template 'google_signup/associate_google'
  end

  it "should create user session if user credentials is valid" do
    allow_any_instance_of(GoogleSignupController).to receive(:full_domain).and_return(@account.full_domain)
    user = add_new_user(@account)
    user.password = "test"
    user.save
    #Associate local to google should not throws any error while creating user session. Can be taken as matcher
    get :associate_local_to_google, params: {:user => {:name => user.name,
                                              :email => user.email,
                                              :uid => "12345678"},
                                     :account => {:google_domain => "freshgenie.com",
                                                 :sub_domain => "freshpo"},
                                     :user_session => {:email=> user.email,
                                                       :password=>"test",
                                                       :remember_me=>"0"}
                                    }
  end

end
