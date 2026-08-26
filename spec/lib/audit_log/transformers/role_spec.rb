# frozen_string_literal: true

require 'spec_helper'
describe AuditLog::Transformers::Role do
  shared_examples :role_transformer do |action, msp_enabled = false|
    let(:case_inputs) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'roles', 'input', "#{action}.json"))) }
    let(:output_file) { msp_enabled ? "msp_#{action}.json" : "#{action}.json" }
    let(:expected_result) { JSON.parse(File.read(Rails.root.join('spec', 'audit_log', 'roles', 'output', output_file))) }

    it "should match the transformation" do
      allow_any_instance_of(Account).to(receive(:msp_enabled?).and_return(true)) if msp_enabled
      role_transformer = described_class.new(case_inputs["data"].deep_symbolize_keys!, {})
      actual_result = role_transformer.transform[:changes]
      expect(actual_result).to match(expected_result)
    end
  end

  describe "create" do
    it_behaves_like :role_transformer, 'create'
  end

  describe "create with msp" do
    it_behaves_like :role_transformer, 'create', true
  end

  describe "update" do
    it_behaves_like :role_transformer, 'update'
  end

  it "#humanize_create: Should not add description" do
    entry = {
      content: {
        type: 'role',
        properties: { description: '', name: 'test_name', privileges: [] },
        changes: {}
      },
      account_id: '1',
    }
    transformer = described_class.new(entry, {})
    result = transformer.humanize_create([])
    expect(result).not_to include(["Added Description <strong></strong>"])
  end

  it "#humanize_update: Should not add description" do
    entry = {
      content: {
        type: 'role',
        properties: { description: nil, name: 'test_name', privileges: [], role_type: 1 },
        changes: {}
      },
      account_id: '1',
    }
    transformer = described_class.new(entry, {})
    result = transformer.humanize_update([], {})
    expect(result.length).to eq(1)
  end

  it "#humanize_update: Should set description to none if it was emptied" do
    entry = {
      content: {
        type: 'role',
        properties: { description: nil, name: 'test_name', privileges: [], role_type: 1 },
        changes: { description: ["Desc", nil] }
      },
      account_id: '1',
    }
    transformer = described_class.new(entry, {})
    result = transformer.humanize_update([], {})
    expect(result).to include(["Modified Description from <strong>Desc</strong> to <strong>None</strong>"])
  end

  it "#humanize_update: Should add the appropriate name and description when the name remains unchanged and the old description is empty" do
    entry = {
      content: {
        type: 'role',
        properties: { description: 'Desc', name: 'test_name', privileges: [], role_type: 1 },
        changes: { description: [nil, 'Desc'] }
      },
      account_id: '1',
    }
    transformer = described_class.new(entry, {})
    result = transformer.humanize_update([], {})
    expect(result).to include(["Updated Admin Role <strong>test_name</strong>"])
    expect(result).to include(["Set Description as <strong>Desc</strong>"])
  end

  it "#humanize_destroy: Should add proper description" do
    entry = {
      content: {
        type: 'role',
        properties: { name: 'test_name', role_type: 1 },
        changes: {}
      },
      account_id: '1',
    }
    transformer = described_class.new(entry, {})
    result = transformer.humanize_destroy([])
    expect(result).to include(["Deleted Admin Role <strong>test_name</strong>"])
  end

  context 'privileges restriction cases' do

    it "#handle_privilege_restrictions: msp_enabled? => enabled" do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      entry = {
        content: {
          type: 'role',
          properties: { description: '', name: 'test_name', privileges: [] },
          changes: {}
        },
        account_id: '1',
      }
      transformer = described_class.new(entry, {})
      final_list = transformer.handle_privilege_restrictions(%w[create_shared_fields edit_shared_fields delete_shared_fields manage_workspace])
      expect(final_list.size).to be(3)
    end
  end

  describe 'privileges restriction cases for IRP' do
    let(:entry) { { content: { type: 'role', properties: { description: '', name: 'test_name', privileges: [] }, changes: {} }, account_id: '1' } }
    let(:transformer) { described_class.new(entry) }

    before do
      allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
      allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(true)
    end

    describe '#handle_privileges_for_irp' do
      subject { transformer.handle_privileges_for_irp(privileges_list) }

      context 'when all feature flags are enabled' do
        let(:privileges_list) do
          %w[ request_for_absence_for_someone_else manage_agent_workschedule manage_agent_load manage_agent_skills ]
        end

        it 'returns all privileges unchanged' do
          expect(subject).to match_array(privileges_list)
        end
      end

      context 'when itsm_agent_availability is disabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
        end

        let(:privileges_list) do
          %w[ request_for_absence_for_someone_else manage_agent_workschedule manage_agent_load manage_agent_skills ]
        end

        it 'removes agent availability privileges' do
          expected_privileges = %w[ manage_agent_load manage_agent_skills ]
          expect(subject).to match_array(expected_privileges)
        end
      end

      context 'when route_iq is disabled' do
        before do
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
        end

        let(:privileges_list) do
          %w[ request_for_absence_for_someone_else manage_agent_load view_assignment_policies manage_agent_skills ]
        end

        it 'removes intelligent routing privileges' do
          expected_privileges = %w[ request_for_absence_for_someone_else manage_agent_skills ]
          expect(subject).to match_array(expected_privileges)
        end
      end

      context 'when itsm_irp_agent_skills is disabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(false)
        end

        let(:privileges_list) do
          %w[ request_for_absence_for_someone_else manage_agent_load manage_agent_skills ]
        end

        it 'removes agent skills privileges' do
          expected_privileges = %w[ request_for_absence_for_someone_else manage_agent_load ]
          expect(subject).to match_array(expected_privileges)
        end
      end

      context 'when multiple features are disabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
        end

        let(:privileges_list) do
          %w[ request_for_absence_for_someone_else manage_agent_load manage_agent_workschedule view_assignment_policies manage_agent_skills ]
        end

        it 'removes privileges for all disabled features' do
          expected_privileges = %w[ manage_agent_skills ]
          expect(subject).to match_array(expected_privileges)
        end
      end

      context 'when all features are disabled' do
        before do
          allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
          allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
          allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(false)
        end

        let(:privileges_list) do
          %w[ request_for_absence_for_someone_else manage_agent_load manage_agent_workschedule view_assignment_policies manage_agent_skills ]
        end

        it 'returns an empty array' do
          expect(subject).to be_empty
        end
      end

      context 'when privileges_list is empty' do
        let(:privileges_list) { [] }

        it 'returns an empty array' do
          expect(subject).to be_empty
        end
      end

      context 'when privileges_list contains non-IRP privileges' do
        let(:privileges_list) do
          %w[ request_for_absence_for_someone_else manage_agent_workschedule some_other_privilege another_privilege ]
        end

        it 'preserves non-IRP privileges' do
          expected_privileges = %w[ some_other_privilege another_privilege ]
          expect(subject).to include(*expected_privileges)
        end
      end
    end
  end

  describe 'privileges restriction cases for Change Risk Management' do
    let_it_be(:entry) { { content: { type: 'role', properties: { description: '', name: 'test_name', privileges: [] }, changes: {} }, account_id: '1' } }
    let(:transformer) { described_class.new(entry) }

    describe '#handle_privileges_for_change_risk' do
      subject { transformer.handle_privileges_for_change_risk(privileges_list) }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:features_included?).and_return(false)
      end

      context 'when all change risk features are enabled' do
        let(:account) { instance_double(Account, change_risk_management_enabled?: true, change_risk_survey_enabled?: true) }
        let(:privileges_list) do
          %w[
            view_change_risk_policies create_change_risk_policies edit_change_risk_policies delete_change_risk_policies
            view_change_risk_profiles create_change_risk_profiles edit_change_risk_profiles delete_change_risk_profiles
            view_change_risk_level edit_change_risk_level
          ]
        end

        it 'returns all privileges unchanged' do
          expect(subject).to match_array(privileges_list)
        end
      end

      context 'when itsm_change_risk_mgmt is disabled' do
        let(:account) { instance_double(Account, change_risk_management_enabled?: false, change_risk_survey_enabled?: false) }

        let(:privileges_list) do
          %w[
            view_change_risk_policies create_change_risk_policies
            view_change_risk_profiles create_change_risk_profiles
            view_change_risk_level edit_change_risk_level
            view_tickets manage_tickets
          ]
        end

        it 'removes all change risk policies privileges' do
          expect(subject).not_to include('view_change_risk_policies')
          expect(subject).not_to include('create_change_risk_policies')
        end

        it 'removes all change risk profiles privileges' do
          expect(subject).not_to include('view_change_risk_profiles')
          expect(subject).not_to include('create_change_risk_profiles')
        end

        it 'removes all risk threshold privileges' do
          expect(subject).not_to include('view_change_risk_level')
          expect(subject).not_to include('edit_change_risk_level')
        end

        it 'preserves non-change-risk privileges' do
          expect(subject).to include('view_tickets')
          expect(subject).to include('manage_tickets')
        end
      end

      context 'when itsm_change_risk_mgmt is enabled but itsm_change_risk_survey is disabled' do
        let(:account) { instance_double(Account, change_risk_management_enabled?: true, change_risk_survey_enabled?: false) }

        let(:privileges_list) do
          %w[
            view_change_risk_policies create_change_risk_policies
            view_change_risk_profiles create_change_risk_profiles
            view_change_risk_level edit_change_risk_level
          ]
        end

        it 'retains policies privileges' do
          expect(subject).to include('view_change_risk_policies')
          expect(subject).to include('create_change_risk_policies')
        end

        it 'retains profiles privileges' do
          expect(subject).to include('view_change_risk_profiles')
          expect(subject).to include('create_change_risk_profiles')
        end

        it 'retains threshold privileges' do
          expect(subject).to include('view_change_risk_level')
          expect(subject).to include('edit_change_risk_level')
        end

        it 'removes survey privileges when survey feature is disabled' do
          list_with_survey = %w[view_change_risk_policies view_change_risk_survey create_change_risk_survey view_tickets]
          result = transformer.handle_privileges_for_change_risk(list_with_survey)
          expect(result).to include('view_change_risk_policies', 'view_tickets')
          expect(result).not_to include('view_change_risk_survey', 'create_change_risk_survey')
        end
      end

      context 'when privileges_list is empty' do
        let(:account) { instance_double(Account, change_risk_management_enabled?: true, change_risk_survey_enabled?: true) }
        let(:privileges_list) { [] }

        it 'returns an empty array' do
          expect(subject).to be_empty
        end
      end

      context 'when privileges_list contains mixed privileges' do
        let(:account) { instance_double(Account, change_risk_management_enabled?: false, change_risk_survey_enabled?: false) }

        let(:privileges_list) do
          %w[
            view_tickets manage_tickets
            view_change_risk_policies
            view_change_risk_profiles
            manage_agents
          ]
        end

        it 'only removes change risk privileges and keeps others' do
          expect(subject).to match_array(%w[view_tickets manage_tickets manage_agents])
        end
      end

      context 'subfeature dependency - survey depends on management' do
        let(:account) { instance_double(Account, change_risk_management_enabled?: false, change_risk_survey_enabled?: false) }
        let(:privileges_list) { %w[view_change_risk_survey create_change_risk_survey] }

        it 'removes all survey privileges when parent feature is disabled' do
          expect(subject).to be_empty
        end
      end

      context 'audit log reflection of role/privilege changes' do
        let(:account) { instance_double(Account, change_risk_management_enabled?: false, change_risk_survey_enabled?: false, features_included?: false) }

        it 'does not reflect change risk privileges in audit when flag is disabled (e.g. new signup accounts)' do
          account_disabled = instance_double(Account, change_risk_management_enabled?: false, change_risk_survey_enabled?: false)
          allow(account_disabled).to receive(:features_included?).and_return(false)
          allow(Account).to receive(:current).and_return(account_disabled)
          privileges = %w[view_change_risk_policies view_change_risk_profiles view_change_risk_level view_tickets]
          result = transformer.handle_privileges_for_change_risk(privileges)
          expect(result).not_to include('view_change_risk_policies', 'view_change_risk_profiles', 'view_change_risk_level')
          expect(result).to include('view_tickets')
        end

        it 'reflects roles and privileges changes in audit when change risk feature is enabled' do
          account_enabled = instance_double(Account, change_risk_management_enabled?: true, change_risk_survey_enabled?: true)
          allow(account_enabled).to receive(:features_included?).and_return(false)
          allow(Account).to receive(:current).and_return(account_enabled)
          privileges = %w[view_change_risk_policies view_change_risk_profiles view_change_risk_level]
          result = transformer.handle_privileges_for_change_risk(privileges)
          expect(result).to match_array(privileges)
        end
      end
    end
  end
end
