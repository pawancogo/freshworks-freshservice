require 'spec_helper'

RSpec.describe Admin::EmailCommandsSettingsController do
  include Ticket::TicketFieldsSpecHelper
  include WorkspaceHelper

  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  it "should go to the index page" do
    get 'index'
    response.should render_template "admin/email_commands_settings/index"
  end

  it "should go to the index page for ESM accounts" do
    ::Subscription::CloudTypes.set_current_as(:esm)
    get 'index'
    response.should render_template "admin/email_commands_settings/index"
    expect(response.body).not_to(include('action: note <br>'))
  end

  it "should go to the index page and account has the custom field" do
    create_custom_field_ticket('custom_text', :text)
    get 'index'
    response.should render_template "admin/email_commands_settings/index"
  end

  it "should edit the delimiter for email commands" do
    get 'index'
    put :update, params: { :account_additional_settings => { :email_cmds_delimeter => "@freshsays" } }
    @account.account_additional_settings.email_cmds_delimeter.should be_eql("@freshsays")
    flash[:notice].should be_eql(I18n.t(:'email_commands_update_success'))
  end

  it "should not edit the delimiter for email commands" do
    get 'index'
    put :update, params: { :account_additional_settings => { :email_cmds_delimeter => ""} }
    @account.account_additional_settings.email_cmds_delimeter.should be_eql("@Simonsays")
    flash[:notice].should =~ /#{I18n.t('email_commands_update_failed')}/
  end
end
