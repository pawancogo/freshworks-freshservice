# frozen_string_literal: true
require 'spec_helper'

describe Import::Zen::Start do
  include WorkspaceHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    admin_agent = create_admin_user(@account)
    @params1 = {zendesk: {}, admin_user_id: admin_agent.id}
  end

  context "Zendesk" do
    it "should run import for zendesk data without error" do
      @params1[:alternate_email] = 'sampletest@gmail.com'
      allow_any_instance_of(Import::Zen::Start).to receive(:extract_zendesk_zip).and_return(true)
      allow_any_instance_of(Import::Zen::Start).to receive(:disable_notification).and_return(true)
      allow_any_instance_of(Account).to receive(:import_set_zendesk_ticket_id).and_return(false)
      allow_any_instance_of(Import::Zen::Start).to receive(:handle_migration).and_return(true)
      allow_any_instance_of(Import::Zen::Start).to receive(:enable_notification).and_return(true)
      allow_any_instance_of(Import::Zen::Start).to receive(:delete_import_files).and_return(true)
      Import::Zen::Start.new(@params1).perform

      Import::Zen::Start.new(@params1).perform
    end

    it "should run import for zendesk data without error and without alternate_email" do
      @params1[:alternate_email] = nil
      allow_any_instance_of(Import::Zen::Start).to receive(:extract_zendesk_zip).and_return(true)
      allow_any_instance_of(Import::Zen::Start).to receive(:disable_notification).and_return(true)
      allow_any_instance_of(Account).to receive(:import_set_zendesk_ticket_id).and_return(false)
      allow_any_instance_of(Import::Zen::Start).to receive(:handle_migration).and_return(true)
      allow_any_instance_of(Import::Zen::Start).to receive(:enable_notification).and_return(true)
      allow_any_instance_of(Import::Zen::Start).to receive(:delete_import_files).and_return(true)
      Import::Zen::Start.new(@params1).perform

      Import::Zen::Start.new(@params1).perform
    end

    it "should run import for zendesk data with error" do

      allow_any_instance_of(Import::Zen::Start).to receive(:handle_error).and_return(true)
      Import::Zen::Start.new(@params1).perform

      Import::Zen::Start.new(@params1).perform
    end
  end
end
