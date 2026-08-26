require 'spec_helper'
load 'spec/support/account_helper.rb'

RSpec.describe Admin::DataExportController do
  include TicketHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before_all do
    User.current = nil
    @account = @account
    @agent = @agent
    @account.data_exports.destroy_all
    create_ticket({status: 2, responder_id: @agent.id, source: 1})
  end

  before(:each) do
    @account.make_current
    login_admin
    allow(FileUtils).to receive(:remove_dir)
  end

  after(:all) do
    out_dir = "#{Rails.root}/tmp/#{@account.id}"
    FileUtils.remove_dir(out_dir, true)
  end

  it 'should redirect to support home path if download url is not valid', :sidekiq_testing_inline do
    get :download, params: { :source => "Random source", :token => "random token" }
    response.should redirect_to "/support/home"
  end

  it 'should enqueue export data workers', :sidekiq_testing_disable do
    allow(controller).to receive(:esm_allowed?).and_return(true)
    Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
    primary_ws = Workspace.primary_workspace
    primary_ws.make_current
    @account.clear_workspaces_from_cache
    post :export, params: {workspace_id: primary_ws.display_id}
    expect(response.status).to be_eql(302)
  end

  it 'should not enqueue export data workers when archive export is on-progress', :sidekiq_testing_disable do
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(true)
    allow_any_instance_of(Account).to receive(:archived_ticket_export?).and_return(true)
    allow_any_instance_of(DataExport).to receive(:completed?).and_return(false)
    allow_any_instance_of(Admin::DataExportController).to receive(:data_export_completed?).and_return(true)
    get :export
    response.should redirect_to "/account"
  end

  it 'should clear terminated export and start new export' do
    allow_any_instance_of(Account).to receive(:ticket_archival?).and_return(false)
    allow_any_instance_of(Account).to receive(:archived_ticket_export?).and_return(false)
    @account.reload.make_current
    @account.reload.data_exports.reload.destroy_all
    user = @account.users.first
    @data_export = @account.data_exports.new(source: DataExport::EXPORT_TYPE[:backup], user_id: user.id, status: DataExport::EXPORT_STATUS[:terminated], last_error: 'Terminated Export')
    @data_export.save
    Account.find_by(id: @account.id).make_current
    allow_any_instance_of(Account).to receive(:id).and_return(@account.id)
    post :export
  end
end
