require 'spec_helper'

describe Itil::GoogleUserGettingStartedController do
    include Redis::OthersRedis

    setup :activate_authlogic 

    before(:each) { log_in(@agent) }

    let(:import){false}

    it_should_behave_like :google_users_import
end