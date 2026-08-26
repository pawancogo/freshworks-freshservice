# frozen_string_literal: true
require 'spec_helper'

describe Import::ZendeskData do
  include WorkspaceHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    admin_agent = create_admin_user(@account)
    @params1 = {zendesk: {}, admin_user_id: admin_agent.id, domain: @account.full_domain}
    create_workspaces({name: 'IT', template_type: 1, display_id: 2, primary: 1})
  end

  context "Zendesk" do
    it "should run import for zendesk data without error" do

      allow_any_instance_of(Import::ZendeskData).to receive(:extract_zendesk_zip).and_return(true)
      allow_any_instance_of(Import::ZendeskData).to receive(:disable_notification).and_return(true)
      allow_any_instance_of(Import::ZendeskData).to receive(:send_success_email).and_return(true)
      allow_any_instance_of(Import::ZendeskData).to receive(:handle_migration).and_return(true)
      allow_any_instance_of(Import::ZendeskData).to receive(:enable_notification).and_return(true)
      allow_any_instance_of(Import::ZendeskData).to receive(:delete_import_files).and_return(true)
      Import::ZendeskData.new(@params1).perform

      Import::ZendeskData.new(@params1).perform
    end

    it "should run import for zendesk data with error" do

      allow_any_instance_of(Import::ZendeskData).to receive(:handle_error).and_return(true)
      Import::ZendeskData.new(@params1).perform

      Import::ZendeskData.new(@params1).perform
    end
  end
end
