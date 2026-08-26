require 'spec_helper'

describe Itil::GoogleUsersImportController do
  include Redis::OthersRedis

  setup :activate_authlogic 

  before(:each) { log_in(@agent) }

  let(:import){true}

  it_should_behave_like :google_users_import

  it 'redirects to requesters list page' do 
    allow_any_instance_of(Account).to receive(:requester_import).and_return(true)
  	get :index
  	flash[:notice].should eql I18n.t('google_import.running')
  	response.should redirect_to itil_requesters_path
  end
end