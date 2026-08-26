# frozen_string_literal: false
require 'spec_helper'

RSpec.describe RolesHelper, type: :helper do
  include Admin::RolesHelper

  class DummyView
    include Admin::RolesHelper
    include Asset::CiTypeToAssetType
  end

  context 'when Copilot feature is present' do
    it 'should return copilot analytics privileges' do
      dummy_view = DummyView.new
      copilot_report_privileges = dummy_view.analytics_permission.any? { |item| item[:id] == 'analytics_view_copilot' }
      expect(copilot_report_privileges).to be(true)
    end
  end

  context 'when va feature in present' do
    it 'should return va analytics privileges' do
      dummy_view = DummyView.new
      allow_any_instance_of(Account).to receive(:virtual_agent).and_return(true)
      va_report_privileges = dummy_view.analytics_permission.any? { |item| item[:id] == 'analytics_view_freddy_ai_agent' }
      expect(va_report_privileges).to be(true)
    end
  end

  context 'when va feature in not present' do
    it 'should not return va analytics privileges' do
      dummy_view = DummyView.new
      Account.current.features.virtual_agent.destroy
      va_report_privileges = dummy_view.analytics_permission.any? { |item| item[:id] == 'analytics_view_freddy_ai_agent' }
      expect(va_report_privileges).to be(false)
    end
  end

  context 'when hr_dat_management flag is present' do
    it 'should return generate_view_docs and generate_view_restrcited_doc dropdown' do
      allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(false)
      allow_any_instance_of(Account).to receive(:major_incident?).and_return(true)
      doc_gen_dropdown = ticket_section
      expect(doc_gen_dropdown[:children][0][:children].map{|f| f[:id]}).to include('generate_view_docs')
    end
  end

  it 'should return generate_view_docs and generate_view_restrcited_doc dropdown' do
    Account.current.features.major_incident.destroy
    allow_any_instance_of(Account).to receive(:old_sandbox?).and_return(false)
    doc_gen_dropdown = ticket_section
    expect(doc_gen_dropdown[:children][0][:children].map{|f| f[:id]}).to include('generate_view_docs')
  end

  it 'should return itom phase1 delete privilege for MI Feature Accounts' do
    allow(current_account).to receive(:oncall_scheduling_enabled?).and_return(false)
    allow(current_account).to receive(:features_included?).with(:major_incident).and_return(false)
    allow(current_account).to receive(:old_sandbox?).and_return(false)
    ticket_privileges = ticket_section
    expect(ticket_privileges[:children][0][:children].map { |f| f[:id] }).to include('delete_meeting')
  end

  describe '#roles_names' do
    let(:dummy_view) { DummyView.new }

    it 'includes onboarding_requests when employee_onboarding feature is enabled' do
      allow(dummy_view).to receive(:current_account).and_return(Account.current)
      allow(Account.current).to receive(:features_included?).and_call_original
      allow(Account.current).to receive(:features_included?).with(:employee_onboarding).and_return(true)
      allow(Account.current).to receive(:ham_enabled?).and_return(false)
      allow(Account.current).to receive(:workload_management_enabled?).and_return(false)

      expect(dummy_view.roles_names).to include('onboarding_requests')
    end

    it 'excludes onboarding_requests when employee_onboarding feature is disabled' do
      allow(dummy_view).to receive(:current_account).and_return(Account.current)
      allow(Account.current).to receive(:features_included?).and_call_original
      allow(Account.current).to receive(:features_included?).with(:employee_onboarding).and_return(false)
      allow(Account.current).to receive(:ham_enabled?).and_return(false)
      allow(Account.current).to receive(:workload_management_enabled?).and_return(false)

      expect(dummy_view.roles_names).not_to include('onboarding_requests')
    end

    it 'includes cmdb tab when ham_enabled? is true' do
      allow(dummy_view).to receive(:current_account).and_return(Account.current)
      allow(Account.current).to receive(:features_included?).and_call_original
      allow(Account.current).to receive(:ham_enabled?).and_return(true)
      allow(Account.current).to receive(:workload_management_enabled?).and_return(false)

      expect(dummy_view.roles_names).to include('cmdb_assets')
    end
  end
end
