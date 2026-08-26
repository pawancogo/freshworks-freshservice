# frozen_string_literal: true
require 'spec_helper'

describe Import::Zen::User do
  include WorkspaceHelper
  include Import::Zen::User

  setup :activate_authlogic

  before(:each) do
    @account.reload
    @account.make_current
    login_admin
    @agent.make_current
  end

  context "Zendesk User" do
    it "should save user role - ESM" do

      @current_account = Account.current
      save_user("<roles>4</roles>")
    end
  end

  it "should save user role - non - ESM" do
    @current_account = Account.current
    save_user("<roles>4</roles>")
  end
end
