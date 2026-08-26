# frozen_string_literal: true
require 'spec_helper'

describe Import::Zen::Group do
  include WorkspaceHelper
  include Import::Zen::Group

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context "Zendesk Group" do
    it "should create a new group when group does not exist" do
      group_name = "Test Group - #{rand(1000)}"
      group_xml = "<group><name>#{group_name}</name></group>"
      @current_account = Account.current
      save_group(group_xml)
      expect(@current_account.reload.groups.reload.find_by(name: group_name)).to be_present
    end

    it "should update an existing group when group exists by import_id or name" do
      @current_account = Account.current
      group = @current_account.groups.last
      group_name, import_id = group.name, rand(1000...10_000)
      group_xml = "<group><name>#{group_name}</name><id>#{import_id}</id></group>"
      save_group(group_xml)
      expect(group.reload.import_id).to eq(import_id)
    end
  end
end
