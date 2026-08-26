# frozen_string_literal: true

require 'spec_helper'

describe Admin::LayoutController do
  setup :activate_authlogic

  before(:each) do
    login_admin
  end

  describe 'when account mode is itsm' do
    it 'should render index page for local closure rules' do
      @account.reload
      @account.technicians.first.make_current
      get :closure_rules, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
      expect(response).to render_template('admin/closure_rules/index')
    end

    context 'when the account is in single workspace mode' do
      it 'should render index page for local closure rules' do
        allow(Workspace).to(receive(:single_workspace_mode).and_return(true))
        get :closure_rules, params: { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
        expect(response).to render_template('admin/closure_rules/index')
      end
    end

    context 'when the account is in multi workspace mode' do
      it 'should not render index page for global closure rules' do
        allow(Workspace).to(receive(:single_workspace_mode).and_return(false))
        @account.reload
        @account.technicians.first.make_current
        get :closure_rules, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        expect(response).to be_redirect
        expect(flash["notice"]).to be_eql("You are not allowed to access this page!")
      end
    end

    it 'should render audit logs if feature is present' do
      @account.reload
      @account.technicians.first.make_current
      get :audit_logs
      expect(response).to render_template('admin/audit_logs/index')
    end

    it 'should render error audit logs if feature is not present' do
      Account.current.features.audit_log.destroy
      @account.reload
      @account.technicians.first.make_current
      get :audit_logs
      expect(response).to render_template('errors/non_covered_feature')
    ensure
      Account.current.features.audit_log.create
    end
  end

  describe 'when account mode is msp', account_mode: :msp do
    it 'should render index page for global closure rules' do
      @account.reload
      @account.technicians.first.make_current
      get :closure_rules, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
      expect(response).to render_template('admin/closure_rules/index')
    end

    it 'should render not found when local closure rules is accessed' do
      @account.reload
      @account.technicians.first.make_current
      get :closure_rules, params: { workspace_id: Client::MSP_CLIENT_DISPLAY_ID }
      expect(response).to be_redirect
      expect(flash["notice"]).to be_eql("You are not allowed to access this page!")
    end
  end
end
