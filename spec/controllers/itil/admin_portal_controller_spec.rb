require 'spec_helper'

describe Admin::PortalController do
  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  it "should display Customize portal page" do
    get :index
    response.body.should =~ /Customize your Public Customer Portal/
    expect(response).to be_successful
  end

  it "should update" do
    agent_ids = []
    3.times do
      agent_ids << add_test_agent(@account).id
    end

    put :update, params: { 
      :id => @account.id,
      :account => { 
        :features => {
          :anonymous_tickets => "0", 
          :open_solutions    => "1", 
          :auto_suggest_solutions => "0", 
          :open_forums=>"1",
          :google_signin=>"1", 
          :signup_link=>"1", 
          :captcha=>"1",
          :hide_portal_forums=>"0",
          :moderate_all_posts=>"1",
          :moderate_posts_with_links=>"0"
        }
      }
    }
    @account.reload
    available_feature = [:open_solutions, :google_signin, :signup_link, :captcha]
    available_feature.each do |feature|
      @account.features_included?(feature).should be_truthy
    end

    restricted_feature = [:anonymous_tickets, :auto_suggest_solutions]
    restricted_feature.each do |feature|
      @account.features_included?(feature).should be_falsey
    end
  end

  context 'when invalid params are sent in update request' do
    it 'updates only whitelisted features' do
      allow_any_instance_of(Admin::PortalController).to receive(:filter_feature_list).and_return(true)
      put :update, params: {
        id: @account.id,
        account: {
          features: {
            anonymous_tickets: '0',
            open_solutions: '1',
            auto_suggest_solutions: '0',
            open_forums:'1',
            google_signin:'1',
            signup_link:'1',
            captcha:'1',
            hide_portal_forums:'0',
            moderate_all_posts:'1',
            moderate_posts_with_links:'0',
            invalid_feature: '1'
          }
        }
      }
      @account.reload
      available_feature = [:open_solutions, :google_signin, :signup_link, :captcha]
      available_feature.each do |feature|
        @account.features_included?(feature).should be_truthy
      end

      restricted_feature = [:invalid_feature]
      restricted_feature.each do |feature|
        @account.features_included?(feature).should be_falsey
      end
    end
  end
end
