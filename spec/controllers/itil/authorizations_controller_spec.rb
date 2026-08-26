# NOTE: THIS IS A COMPLETE RE-WRITE OF spec/controllers/authorizations_controller_spec.rb
# DEAD-CODE:
# load_authorization
# create_for_oauth2 - some conditions
# create_for_email_marketing_oauth
# create_for_facebook
# create_session
# show_deleted_message
# make_usr_active
# create_for_sso
# create_from_hash

require 'spec_helper'

describe AuthorizationsController do
  setup :activate_authlogic

  before_all do
    @account = create_test_account
    @user = add_agent(@account,{:role_ids => ["#{@account.roles.first.id}"]})
    @google_calendar_app = FactoryBot.build(:installed_application, 
                                                {
                                                  :application_id => 19,
                                                  :account_id => @account.id, 
                                                  :configs => { :inputs => {}}
                                                })
    @google_calendar_app.save!

    @google_contacts_app = FactoryBot.build(:installed_application, 
                                                {
                                                  :application_id => 4,
                                                  :account_id => @account.id, 
                                                  :configs => { :inputs => {}}
                                                })
    @google_contacts_app.save!

    @box_app = FactoryBot.build(:installed_application, 
                                                {
                                                  :application_id => 25,
                                                  :account_id => @account.id, 
                                                  :configs => { :inputs => {}}
                                                })
    @box_app.save!
  end

  before(:each) do
    @account.make_current
    log_in(@user)
    allow_any_instance_of(OAuth2::AccessToken).to receive(:refresh!).and_return(OAuth2::AccessToken.new(nil, nil))
  end

  def google_calendar_auth_header

    OmniAuth::AuthHash.new(
          { credentials: { expires: true,
                              expires_at: "1403449470",
                              refresh_token: "dummytoken",
                              token: 'dummytoken'
                            }, 
            :extra => { :raw_info => { :email => Faker::Internet.email,
                                       :family_name=>Faker::Name.name.split(" ")[0], 
                                       :gender=>"male", 
                                       :given_name=>Faker::Name.name.split(" ")[0], 
                                       :hd=>"freshdesk.com", 
                                       :id=>"102416485588144939702",
                                       :link=>"https://plus.google.com/102416485588144939702", 
                                       :locale=>"en", 
                                       :name=>Faker::Name.name, 
                                       :picture=>"https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg", 
                                       :verified_email=>true
                                      }
                      },
            :info => { :email=>Faker::Internet.email, 
                       :first_name=>Faker::Name.name.split(" ")[0], 
                       :image=>"https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg", 
                       :last_name=>Faker::Name.name.split(" ")[0], 
                       :name=>Faker::Name.name
                      },
            'provider' => "google_calendar",
            :uid=>"102416485588144939702"}) 
  end


  describe "GET #create" do

    # context "successful" do
      it "should create authorization for google calendar" do
        @request.env["omniauth.origin"] = "id=#{@account.id}&app_name=google_calendar"
        @request.env["omniauth.auth"] = google_calendar_auth_header
        get :create, params: { :code=>"4/AjFGM3kabI0u9GpZlIrA2MLyjNWr.AsBTJLpfhu8cdJfo-QBMszueosWGjQI", :provider=>"google_calendar" }
        response.location.should eql "#{portal_url}/integrations/user_credentials/oauth_install/google_calendar"
      end

      it "should create authorization for google calendar - with portal id number passed as URL param 'pid'" do
        @request.env["omniauth.origin"] = "pid=#{@account.portals.first.id}&app_name=google_calendar"
        @request.env["omniauth.auth"] = google_calendar_auth_header
        get :create, params: { :code=>"4/AjFGM3kabI0u9GpZlIrA2MLyjNWr.AsBTJLpfhu8cdJfo-QBMszueosWGjQI", :provider=>"google_calendar" }
        response.location.should eql "#{portal_url}/integrations/user_credentials/oauth_install/google_calendar"
      end

      it "should create authorization for google calendar - with portal id number passed" do
        @request.env["omniauth.origin"] = @account.portals.first.id.to_s
        @request.env["omniauth.auth"] = google_calendar_auth_header
        get :create, params: { :code=>"4/AjFGM3kabI0u9GpZlIrA2MLyjNWr.AsBTJLpfhu8cdJfo-QBMszueosWGjQI", :provider=>"google_calendar" }
        response.location.should eql "#{portal_url}/integrations/user_credentials/oauth_install/google_calendar"
      end

      it "should create authorization for google contacts" do 
        inst_obj = Integrations::InstalledApplication.find_by(application_id: 4)
        inst_obj.destroy unless inst_obj.blank?

        @request.env["omniauth.origin"] = "install"
        @request.env["omniauth.auth"] = OmniAuth::AuthHash.new(
                                              { credentials: { secret: "dummysecret",
                                                                  token: "dummytoken"},
                                                :info=>{ :email=>Faker::Internet.email,
                                                         :name=>Faker::Name.name,
                                                         :uid=>Faker::Internet.email
                                                        },
                                                :provider=>"google_contacts", 
                                                :uid=>Faker::Internet.email
                                              })
        get :create, params: { :origin=>"install",
                     oauth_token: "dummytoken",
                     oauth_verifier: "dummytoken",
                     :provider=>"google_contacts" }
        response.location.should eql "#{portal_url}/integrations/applications/oauth_install/google_contacts"
      end

      it "should create authorization for box" do 
        inst_obj = Integrations::InstalledApplication.find_by(application_id: 4)
        inst_obj.destroy unless inst_obj.blank?
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        @request.env["omniauth.origin"] = "pid=#{@account.portals.first.id}&app_name=box"
        @request.env["omniauth.auth"] = OmniAuth::AuthHash.new(
          { credentials: { expires: true,
                              expires_at: "1403449470",
                              refresh_token: "dummytoken",
                              token: 'dummytoken'
                            },
            :extra => { raw_info: { login: Faker::Internet.email }},
            :info => { email: Faker::Internet.email,
                       first_name: Faker::Name.name.split(" ")[0],
                       image: "https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg",
                       last_name: Faker::Name.name.split(" ")[0],
                       name: Faker::Name.name
                      },
            'provider' => "box",
            :uid => "102416485588144939702"})
        get :create, params: { origin: "install",
                     oauth_token: "dummytoken",
                     oauth_verifier: "dummytoken",
                     provider: "box",
                     user_id: @user.id }
        response.location.should eql "#{portal_url}/a/admin/marketplace/gallery/rd/integrations/user_credentials/oauth_install/box"
      end

      it "should create authorization for box for requester" do
        requester = add_new_user(@account)
        log_in(requester)
        inst_obj = Integrations::InstalledApplication.find_by(application_id: 4)
        inst_obj.destroy if inst_obj.present?
        allow_any_instance_of(Account).to receive(:freshid_org_v2_enabled?).and_return(true)
        @request.env["omniauth.origin"] = "pid=#{@account.portals.first.id}&app_name=box"
        @request.env["omniauth.auth"] = OmniAuth::AuthHash.new(
          { credentials: { expires: true,
                              expires_at: "1403449470",
                              refresh_token: "dummytoken",
                              token: 'dummytoken'
                            }, 
            :extra => { raw_info: { login: Faker::Internet.email } },
            :info => { email: Faker::Internet.email,
                       first_name: Faker::Name.name.split(" ")[0],
                       image: "https://lh3.googleusercontent.com/-gmWGnkpBsXU/AAAAAAAAAAI/AAAAAAAAACE/l4RmjyYB_z4/photo.jpg",
                       last_name: Faker::Name.name.split(" ")[0],
                       name: Faker::Name.name
                      },
            'provider' => "box",
            :uid => "102416485588144939702"})
        get :create, params: { origin: "install",
                     oauth_token: "dummytoken",
                     oauth_verifier: "dummytoken",
                     provider: "box",
                     user_id: requester.id }
        response.location.should eql "#{portal_url}/support/integrations/user_credentials/oauth_install/box"
      end

    # end

  end

  describe "GET #failure" do
    # failure method is used inside create.
    # since it doesn't redirect when used inside an action, it is considered as a separate action for coverage purpose
    it "should fail if no omniauth header is present" do
      inst_obj = Integrations::InstalledApplication.find_by(application_id: 4)
      inst_obj.destroy unless inst_obj.blank?
      @request.env["omniauth.origin"] = nil
      @request.env["omniauth.auth"] = nil
      get :failure, params: { :origin=>"install",
                   oauth_token: "dummytoken",
                   oauth_verifier: "dummytoken",
                   :provider=>"google_contacts" }
      response.should be_redirect
      flash[:notice].should eql I18n.t(:'flash.g_app.authentication_failed')
    end
  end

  describe "DELETE #destroy" do
    it "should delete existing authorization" do
      authorization = FactoryBot.build(:authorization, {:provider => "google_calendar",
                    :uid => rand(1e9...1e10).to_i.to_s, :user_id => @user.id, :account_id => @account.id })
      authorization.save!
      @request.env["omniauth.origin"] = "install"
      @request.env["omniauth.auth"] = OmniAuth::AuthHash.new(
                                            { credentials: { secret: "dummytoken",
                                                                token: "dummytoken"},
                                              :info=>{ :email=>Faker::Internet.email,
                                                       :name=>Faker::Name.name,
                                                       :uid=>Faker::Internet.email
                                                      },
                                              :provider=>"box", 
                                              :uid=>Faker::Internet.email
                                            })
      delete :destroy, params: { :origin =>"install",
                      oauth_token: "dummytoken",
                      oauth_verifier: "dummytoken",
                      :provider =>"box",
                      :id => authorization.id }
      response.should redirect_to root_url
      @user.authorizations.find_by(id: authorization.id).should eql nil
    end

    it 'test for dead code' do
      instance = described_class.new
      instance.instance_variable_set(:@current_user, @user)
      allow_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(true)
      expect_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal)
      allow_any_instance_of(AuthenticationSystem).to receive(:redirect_back_or_default).and_return(true)
      allow_any_instance_of(Mobile::MobileHelperMethods).to receive(:is_native_mobile?).and_return(false)
      instance.create_session
    end
    it 'test for dead code else case' do
      instance = described_class.new
      instance.instance_variable_set(:@current_user, @user)
      expect_any_instance_of(AuthenticationSystem).to receive(:grant_day_pass_for_portal).and_return(false)
      instance.create_session
    end
  end

end
