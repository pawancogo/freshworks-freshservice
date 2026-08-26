# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Problem::WatchersController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include Itil::ProblemHelper
  include RolesHelper

  before(:each) do
    setup
  end

  let(:problem) { create_problem }

  let(:user) { add_test_agent(@account) }

  before(:each) do
    stub_private_api
  end

  after(:each) do
    stub_public_api
  end

  def wrap_cname(params)
    { watcher: params }
  end

  it_behaves_like 'api_watchers', module_name: :problem
end
