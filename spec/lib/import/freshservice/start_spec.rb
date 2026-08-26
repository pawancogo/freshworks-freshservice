# frozen_string_literal: true
require 'spec_helper'

describe Import::Freshservice::Start, type: :model do
  include WorkspaceHelper

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
    admin_agent = create_admin_user(@account)
    @params1 = {freshservice: {}, admin_user_id: admin_agent.id}
  end

  context "freshservice" do

    it "should run import for freshservice data" do
      @params1[:alternate_email] = 'sampletest@gmail.com'
      allow_any_instance_of(Import::Freshservice::Start).to receive(:extract_zip).and_return(true)
      allow_any_instance_of(Import::Freshservice::Start).to receive(:disable_notification).and_return(true)
      allow_any_instance_of(Import::Freshservice::Start).to receive(:enable_notification).and_return(true)
      allow_any_instance_of(Import::Freshservice::Start).to receive(:delete_import_files).and_return(true)
      allow_any_instance_of(Import::Freshservice::Start).to receive(:handle_error).and_return(true)
      Import::Freshservice::Start.new(@params1).perform
    end
  end
end
