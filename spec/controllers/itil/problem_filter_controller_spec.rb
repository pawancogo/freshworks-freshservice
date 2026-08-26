require 'spec_helper'

describe Wf::ItilFilterController do
  include Itil::ItilModuleHelper

  setup :activate_authlogic

  before(:each) do
  	@account.make_current
    log_in(@agent)
  end

  let(:mod) { "problem" }

  it_should_behave_like :ItilFilter
end
