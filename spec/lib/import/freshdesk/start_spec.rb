# frozen_string_literal: true
require 'spec_helper'

describe Import::Freshdesk::Start, type: :model do
  include WorkspaceHelper
  include Import::CommonFunctions

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    admin_agent = create_admin_user(@account)
    @params1 = {freshdesk: {api_key: 'test'}, admin_user_id: admin_agent.id}
  end

  context "freshdesk" do
    it "should run import for freshdesk data without error" do
      @params1[:alternate_email] = 'sampletest@gmail.com'
      workspace_context = Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:extract_zip).and_return("testpath")
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:disable_notification).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:set_current_context_by_id).and_return(workspace_context)
      allow_any_instance_of(Import::Freshdesk::FdFsCommonMigrations).to receive(:run_import).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:handle_error).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:handle_migration).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:enable_notification).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:delete_import_files).and_return(true)
      expect(FsLogger).to receive(:import).at_least(2)
      Import::Freshdesk::Start.new(@params1).perform

      Import::Freshdesk::Start.new(@params1).perform
    end

    it "should run import for freshdesk data without error and alternate_email" do
      @params1[:alternate_email] = nil
      workspace_context = Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id]
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:extract_zip).and_return("testpath")
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:disable_notification).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:set_current_context_by_id).and_return(workspace_context)
      allow_any_instance_of(Import::Freshdesk::FdFsCommonMigrations).to receive(:run_import).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:handle_error).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:handle_migration).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:enable_notification).and_return(true)
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:delete_import_files).and_return(true)
      Import::Freshdesk::Start.new(@params1).perform

      Import::Freshdesk::Start.new(@params1).perform
    end

    it "should run import for freshdesk data with error" do
      @params1[:alternate_email] = 'sampletest@gmail.com'
      allow_any_instance_of(Import::Freshdesk::Start).to receive(:handle_error).and_return(true)
      Import::Freshdesk::Start.new(@params1).perform

      Import::Freshdesk::Start.new(@params1).perform
    end
  end
end
