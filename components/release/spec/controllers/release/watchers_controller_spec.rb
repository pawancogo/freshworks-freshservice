# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Release::WatchersController, type: :controller, v2_controller: true do
  routes { Release::Engine.routes }

  include Itil::ReleaseHelper
  include RolesHelper

  before(:each) do
    setup
  end

  let(:release) { create_release }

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

  it_behaves_like 'api_watchers', module_name: :release
  it_behaves_like 'advanced_filters_v2 watcher bulk actions', module_name: 'release'
end
