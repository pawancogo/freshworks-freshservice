# frozen_string_literal: true
require 'spec_helper'
require_relative("../../../components/ams/spec/helpers/ams/workspaces_helper")

describe BackToWork::DataSeedWorker, :sidekiq_testing_inline do
  include BackToWork::Constants
  include WorkspaceHelper
  include Ams::WorkspacesHelper

  before { @agent.make_current }
  before_all do
    @wf_position = 0
    @target_url = 'http://sandeep.com/webhooks/sample/webhook/to/get/data'
  end

  before(:each) do
    stub_request(:any, 'http://sandeep.com/webhooks/sample/webhook/to/get/data')
    .to_return do |request|
      {
        body: request.body,
        status: 200,
        headers: { 'Content-Type' => 'application/json' }
      }
    end
  end

  before(:each) do
    allow_any_instance_of(Ams::ProxyService).to receive(:perform).and_return(workspace_data(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID))
  end

  it 'should seed the service catalog and workflows on app installation for esm enabled account' do
    Sidekiq::Testing.inline! { BackToWork::DataSeedWorker.perform_async({targetUrl: @target_url}) }
  end
end
