# frozen_string_literal: true
require_relative '../../../spec_helper'
require Rails.root.join('spec/support/sla_policies_helper')
require_relative '../../../support/sla_policy_helper'

RSpec.shared_examples 'sla_policy' do |mod, policy_enabled_method|
  before(:each) do
    log_in(@agent)
    allow_any_instance_of(Account).to receive(policy_enabled_method).and_return(true)
  end

  it 'should render new template' do
    get :new, params: { mod: mod }
    expect(response).to render_template('sla/admin/sla_policies/new')
  end

  it 'should render edit template' do
    get :edit, params: { id: Faker::Number.number(digits: 2), mod: mod }
    expect(response).to render_template('sla/admin/sla_policies/edit')
  end

  it 'should return access denied if policy is not enabled' do
    allow_any_instance_of(Account).to receive(policy_enabled_method).and_return(false)
    get :new, params: { mod: mod }
    expect(flash[:notice]).to eq(I18n.t(:'flash.general.access_denied'))
    expect(response).to redirect_to(eval(Helpdesk::ACCESS_DENIED_ROUTE))
  end

  it 'should return access denied if itil_enabled? is false' do
    allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
    allow_any_instance_of(Account).to receive(:itil_enabled?).and_return(false)
    allow_any_instance_of(Workspace).to receive(:itil_enabled?).and_return(false)
    get :new, params: { mod: mod }
    expect(flash[:notice]).to eq(I18n.t(:'flash.general.access_denied'))
    expect(response).to redirect_to(eval(Helpdesk::ACCESS_DENIED_ROUTE))
  end

  context '#enable_feature' do
    before do
      allow_any_instance_of(Account).to receive(:itil_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(policy_enabled_method).and_return(false)
    end

    it 'should return access_denied if action is enable_feature and policy is enabled' do
      allow_any_instance_of(Account).to receive(policy_enabled_method).and_return(true)
      get :enable_feature, params: { mod: mod }
      expect(flash[:notice]).to eq(I18n.t(:'flash.general.access_denied'))
      expect(response).to redirect_to(support_login_url)
    end

    it 'should create config in enable_feature' do
      get :enable_feature, params: { mod: mod }
      expect(flash[:notice]).to eq(I18n.t('audit_log.sla_policy.feature_enabled',  module: I18n.t("audit_log.sla_policy.module_name.#{mod}") ))
      expect(response).to redirect_to('/ws/2/admin/sla_policies')
    end

    it 'should return error in enable_feature' do
      allow(::Config).to receive(:sla_policy=).and_raise(StandardError)
      get :enable_feature, params: { mod: mod }
      expect(flash[:error]).to eq(I18n.t('common.something_went_wrong'))
      expect(response).to redirect_to('/ws/2/admin/sla_policies')
    end

    it 'should log error in enable_feature' do
      allow(::Config).to receive(:sla_policy=).and_raise(StandardError)
      allow(Rails.logger).to receive(:info).and_call_original
      expect(Rails.logger).to receive(:info).with(/Error=>StandardError \n Backtrace=>/)
      get :enable_feature, params: { mod: mod }
    end

    if mod == :problem
      before do
        field = Itil::ProblemField.new(
          name: 'due_by',
          label: 'Due Date',
          field_type: 'default_due_by',
          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
        )
        field.save!
        Itil::CustomFormFieldWsMapping.create(position: field.position.to_i + 1, field_id: field.id, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      it 'should remove due by field' do
        expect(Problem::Public::FieldService).to receive(:remove_due_by_field)
        get :enable_feature, params: { mod: mod }
      end

      it 'should clear field cache' do
        expect(Problem::Public::FieldService).to receive(:clear_field_cache)
        get :enable_feature, params: { mod: mod }
      ensure
        Account.current.problem_fields.detect { |f| f.field_type == 'default_due_by' }.update!(deleted: false)
      end

      it 'should validate due by field is soft deleted' do
        get :enable_feature, params: { mod: mod }
        expect(Account.current.problem_fields.detect { |f| f.field_type == 'default_due_by' }.deleted).to be_truthy
      end

      it 'should validate cache is cleared' do
        get :enable_feature, params: { mod: mod }
        expect(Workspace.current.instance_variable_get(:@cached_problem_fields)).to be_nil
      end

      it 'should clear workspace cache if esm enhancements is enabled' do
        esm_before
        allow(@controller).to receive(:check_user_workspace).and_return(true)
        expect(Cache::Memcache::Workspace).to receive(:clear_field_caches).with(account_id: @account.id, entity: 'Itil::ProblemField', workspace_id: @primary_ws.display_id)
        get :enable_feature, params: { mod: mod, workspace_id: @primary_ws.display_id }
      end
    end
  end
end

RSpec.describe Sla::Admin::SlaPoliciesController do
  include SlaPolicyHelper
  include WorkspaceTestHelper
  setup :activate_authlogic

  context 'sla_policy_for_change' do
    it_behaves_like 'sla_policy', :change, :change_sla_policy_enabled?
  end

  context 'sla_policy_for_problem' do
    it_behaves_like 'sla_policy', :problem, :problem_sla_policy_enabled?
  end
end
