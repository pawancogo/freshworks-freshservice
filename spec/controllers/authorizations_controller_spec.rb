# frozen_string_literal: true
require 'spec_helper'

RSpec.describe AuthorizationsController do
  setup :activate_authlogic

  before_all do
    #@account = create_test_account
    @user = add_test_agent(@account)
    @new_installed_application = FactoryBot.build(:installed_application, 
                                                {
                                                  :application_id => 19,
                                                  :account_id => @account.id, 
                                                  :configs => { :inputs => {}}
                                                })
    @new_installed_application.save!
    @auth_data = FactoryBot.build(:authorization, {provider: "facebook",
                    uid: "#{SecureRandom.hex(3)}", user_id: @user.id, account_id: @account.id })
    @data = @auth_data.save!
  end

  it "should fail for incorrect oauth params for gmail" do
    @request.env["omniauth.origin"] = "id=#{@account.id}"
    @request.env["omniauth.auth"] = OmniAuth::AuthHash.new()
    session[:return_to] = "/support/login"
    get :create, params: { code: "4/AjFGM3kabI0u9GpZlIrA2MLyjNWr.AsBTJLpfhu8cdJfo-QBMszueosWGjQI", provider: "gmail" }
    response.should redirect_to "#{portal_url}/support/login"
  end

  it "should not throw 500 when it has no origin and invaild provider" do
    session[:return_to] = "/support/login"
    get :failure, params: { provider: "<iframe src=\"http://example.com\">" }
    response.should redirect_to  "#{portal_url}"
  end

  it "should fail for incorrect oauth params for gmail" do
    @request.env["omniauth.origin"] = "id=#{@account.id}"
    @request.env["omniauth.auth"] = OmniAuth::AuthHash.new()
    session[:return_to] = "/support/login"
    get :create, params: { code: "dummytoken", provider: "outlook" }
    response.should redirect_to "#{portal_url}/support/login"
  end

  it "should create authorization for google calendar" do
    oauth2_access_token = double(OAuth2::AccessToken, token: 'sometoken')
    allow(OAuth2::AccessToken).to receive(:from_hash).with(anything, anything).and_return(oauth2_access_token)
    allow(oauth2_access_token).to receive(:refresh!).and_return(oauth2_access_token)
    stub_request(:post, "https://accounts.google.com/o/oauth2/token").
    with(
      body: { 'client_id' => /.*/, 'client_secret' => /.*/, 'grant_type' => 'refresh_token', 'refresh_token' => /.*/ },
      headers: {
        'Accept' => '*/*',
        'Accept-Encoding' => /.*/,
        'Content-Type' => /.*/,
        'User-Agent' => /.*/
      }).to_return(status: 200, body: '', headers: {})
    @request.env["omniauth.origin"] = "id=#{@account.id}&app_name=google_calendar"
    @request.env["omniauth.auth"] = OmniAuth::AuthHash.new(
      { credentials: { expires: true,
                       expires_at: "1403449470",
                       refresh_token: "dummytoken",
                       token: 'dummytoken'
                     },
        extra: { raw_info: { email: "sathish@freshdesk.com",
                             family_name: "Babu",
                             gender: "male",
                             given_name: "Sathish",
                             hd: "freshdesk.com",
                             id: "102416485588144939702",
                             link: "https://plus.google.com/102416485588144939702",
                             locale: "en",
                             name: "Sathish Babu",
                             picture: "https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg",
                             verified_email: true
                            }
                  },
        info: { email: "sathish@freshdesk.com",
                 first_name: "Sathish",
                 image: "https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg",
                 last_name: "Babu",
                 name: "Sathish Babu"
                },
        'provider' => "google_calendar",
        uid: "102416485588144939702"
      }
    )
    get :create, params: { code: '4/AjFGM3kabI0u9GpZlIrA2MLyjNWr.AsBTJLpfhu8cdJfo-QBMszueosWGjQI', provider: 'google_calendar' }
    response.location.should eql "#{portal_url}/integrations/user_credentials/oauth_install/google_calendar"
  end

end
