# frozen_string_literal: true
require_relative '../../spec_helper'
RSpec.describe Problem::AssetsController, type: :controller, v2_controller: true do
  routes { Problem::Engine.routes }

  include Itil::ProblemHelper
  include RolesHelper
  include Cmdb::CmdbTestHelper
  include WorkspacesHelper
  include WorkspaceHelper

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
    { asset: params }
  end

  it_behaves_like 'itil_assets', module_name: :problem
end
