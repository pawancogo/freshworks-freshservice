# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Seeds::Workspace::Itsm::ChangeRiskPolicies, type: :model do
  let(:workspace) { account.workspaces.find_by(primary: true) || create(:workspace, account: account, primary: true) }
  let(:seeder) { described_class.new(workspace_id: workspace.display_id) }
  let(:account) { Account.current }

  before(:each) do
    allow(seeder).to receive(:current_account).and_return(account)
    allow(seeder).to receive(:current_workspace).and_return(workspace)
    allow(account).to receive(:itsm_change_risk_mgmt?).and_return(true)
  end

  describe '#seed' do
    it 'creates two risk profiles in the primary workspace' do
      expect { seeder.seed }.to change { RiskProfiles::RiskProfile.count }.by(2)

      profiles = account.risk_profiles.where(workspace_id: workspace.display_id)
      expect(profiles.pluck(:name)).to contain_exactly(
        'Standard Change Risk Profile',
        'Emergency Change Risk Profile'
      )
    end

    it 'creates risk profiles with active status' do
      seeder.seed

      profiles = account.risk_profiles.where(workspace_id: workspace.display_id)
      expect(profiles.pluck(:status).uniq).to eq(['active'])
    end

    it 'creates standard risk profile with equal_weights config' do
      seeder.seed

      profile = account.risk_profiles.find_by(api_name: 'standard_change_risk_profile')
      expect(profile.config['type']).to eq(RiskProfiles::Public::Constants::CONFIG_TYPE[:equal_weights])
      expect(profile.config['weightage_distribution'].keys.size).to eq(9)
    end

    it 'creates emergency risk profile with manual_weights config' do
      seeder.seed

      profile = account.risk_profiles.find_by(api_name: 'emergency_change_risk_profile')
      expect(profile.config['type']).to eq(RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights])
      expect(profile.config['weightage_distribution'].keys.size).to eq(8)
    end

    it 'creates two risk policies in the primary workspace' do
      expect { seeder.seed }.to change {
        Policy::Change::RiskPolicy.unscoped.where(
          account_id: account.id,
          workspace_id: workspace.display_id,
          module_type: Policy::Constants::MODULE_TYPE[:change],
          policy_type: Policy::Constants::POLICY_TYPE[:risk_policy]
        ).count
      }.by(2)
    end

    it 'creates risk policies with correct positions' do
      seeder.seed

      policies = Policy::Change::RiskPolicy.unscoped.where(
        account_id: account.id,
        workspace_id: workspace.display_id
      ).order(:position)

      expect(policies.first.name).to eq('Standard Change Risk Policy')
      expect(policies.first.position).to eq(1)
      expect(policies.second.name).to eq('Emergency Change Risk Policy')
      expect(policies.second.position).to eq(2)
    end

    it 'creates risk policies as active and published' do
      seeder.seed

      policies = Policy::Change::RiskPolicy.unscoped.where(
        account_id: account.id,
        workspace_id: workspace.display_id
      )

      policies.each do |policy|
        expect(policy.active).to be true
        expect(policy.status).to eq('published')
      end
    end

    it 'links each risk policy to its corresponding risk profile' do
      seeder.seed

      standard_profile = account.risk_profiles.find_by(api_name: 'standard_change_risk_profile')
      standard_policy = Policy::Change::RiskPolicy.unscoped.find_by(
        account_id: account.id,
        api_name: 'standard_change_risk_policy'
      )
      expect(standard_policy.risk_profile_id).to eq(standard_profile.id)

      emergency_profile = account.risk_profiles.find_by(api_name: 'emergency_change_risk_profile')
      emergency_policy = Policy::Change::RiskPolicy.unscoped.find_by(
        account_id: account.id,
        api_name: 'emergency_change_risk_policy'
      )
      expect(emergency_policy.risk_profile_id).to eq(emergency_profile.id)
    end

    it 'creates policy_detail records for each policy' do
      seeder.seed

      policies = Policy::Change::RiskPolicy.unscoped.where(
        account_id: account.id,
        workspace_id: workspace.display_id
      )

      policies.each do |policy|
        expect(policy.policy_detail).to be_present
      end
    end

    it 'sets standard policy condition_data to match Standard change type and Open status' do
      seeder.seed

      policy = Policy::Change::RiskPolicy.unscoped.find_by(account_id: account.id, api_name: 'standard_change_risk_policy')
      conditions = policy.condition_data[:all]
      expect(conditions.size).to eq(2)
      expect(conditions.first[:name]).to eq('change_type')
      expect(conditions.first[:value]).to eq(Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:standard].to_s)
      expect(conditions.second[:name]).to eq('status')
      expect(conditions.second[:value]).to eq(Itil::ChangeConstants::OPEN.to_s)
    end

    it 'sets emergency policy condition_data to match Emergency change type and Open status' do
      seeder.seed

      policy = Policy::Change::RiskPolicy.unscoped.find_by(account_id: account.id, api_name: 'emergency_change_risk_policy')
      conditions = policy.condition_data[:all]
      expect(conditions.size).to eq(2)
      expect(conditions.first[:name]).to eq('change_type')
      expect(conditions.first[:value]).to eq(Itil::ChangeConstants::TYPE_KEYS_BY_TOKEN[:emergency].to_s)
      expect(conditions.second[:name]).to eq('status')
      expect(conditions.second[:value]).to eq(Itil::ChangeConstants::OPEN.to_s)
    end

    it 'sets standard policy action_data with weighted average distribution' do
      seeder.seed

      policy = Policy::Change::RiskPolicy.unscoped.find_by(account_id: account.id, api_name: 'standard_change_risk_policy')
      expect(policy.action_data[:weightable_distribution]).to eq(Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity])
      expect(policy.action_data[:risk_assessment_sources][:risk_profile][:enabled]).to be true
      expect(policy.action_data[:risk_assessment_sources][:risk_profile][:weight]).to eq(1)
    end

    it 'sets emergency policy action_data with highest severity distribution' do
      seeder.seed

      policy = Policy::Change::RiskPolicy.unscoped.find_by(account_id: account.id, api_name: 'emergency_change_risk_policy')
      expect(policy.action_data[:weightable_distribution]).to eq(Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity])
      expect(policy.action_data[:risk_assessment_sources][:risk_profile][:enabled]).to be true
      expect(policy.action_data[:risk_assessment_sources][:survey][:enabled]).to be false
    end

    context 'standard risk profile score_conditions' do
      before { seeder.seed }

      let(:profile) { account.risk_profiles.find_by(api_name: 'standard_change_risk_profile') }
      let(:field_conditions) { profile.score_conditions['field_conditions'] }

      it 'configures all 9 expected parameters' do
        expected_fields = %w[
          change_reason_description change_impact_description change_plan_description
          backout_plan_description wf_blackout_window wf_maintenance_window_present
          changes_in_maintenance_window_count maintenance_window_breached approval_status
        ]
        expect(field_conditions.keys).to match_array(expected_fields)
      end

      it 'scores Reason for Change: not empty=0, empty=10' do
        groups = field_conditions['change_reason_description']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_not_empty' }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_empty' }['score']).to eq(10)
      end

      it 'scores Impact Details: not empty=0, empty=5' do
        groups = field_conditions['change_impact_description']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_not_empty' }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_empty' }['score']).to eq(5)
      end

      it 'scores Change roll-out plan: not empty=0, empty=10' do
        groups = field_conditions['change_plan_description']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_not_empty' }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_empty' }['score']).to eq(10)
      end

      it 'scores Change backout plan: not empty=0, empty=10' do
        groups = field_conditions['backout_plan_description']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_not_empty' }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_empty' }['score']).to eq(10)
      end

      it 'scores Overlapping Blackout Window: selected=10, not selected=0' do
        groups = field_conditions['wf_blackout_window']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['value'] == true }['score']).to eq(10)
        expect(groups.find { |g| g['conditions'].first['value'] == false }['score']).to eq(0)
      end

      it 'scores Maintenance window: selected=0, not selected=5' do
        groups = field_conditions['wf_maintenance_window_present']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['value'] == true }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['value'] == false }['score']).to eq(5)
      end

      it 'scores Changes in maintenance window: <=10 scores 5, >10 scores 8' do
        groups = field_conditions['changes_in_maintenance_window_count']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'less_than_or_eql' }['score']).to eq(5)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'greater_than' }['score']).to eq(8)
      end

      it 'scores Maintenance window breached: selected=8, not selected=0' do
        groups = field_conditions['maintenance_window_breached']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['value'] == true }['score']).to eq(8)
        expect(groups.find { |g| g['conditions'].first['value'] == false }['score']).to eq(0)
      end

      it 'scores Approval: includes Rejected/Cancelled/Not Requested=10, Requested=6, Approved=0' do
        groups = field_conditions['approval_status']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'includes' }['score']).to eq(10)
        expect(groups.find { |g| g['conditions'].first['value'] == '0' }['score']).to eq(6)
        expect(groups.find { |g| g['conditions'].first['value'] == '1' }['score']).to eq(0)
      end
    end

    context 'emergency risk profile score_conditions and weights' do
      before { seeder.seed }

      let(:profile) { account.risk_profiles.find_by(api_name: 'emergency_change_risk_profile') }
      let(:field_conditions) { profile.score_conditions['field_conditions'] }
      let(:weights) { profile.config['weightage_distribution'] }

      it 'configures all 8 expected parameters' do
        expected_fields = %w[
          change_reason_description change_impact_description change_plan_description
          backout_plan_description wf_blackout_window approval_status group_id owner_id
        ]
        expect(field_conditions.keys).to match_array(expected_fields)
      end

      it 'assigns weight 11 to Reason for Change and scores not empty=0, empty=10' do
        expect(weights['change_reason_description']).to eq(11)
        groups = field_conditions['change_reason_description']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_not_empty' }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_empty' }['score']).to eq(10)
      end

      it 'assigns weight 16 to Impact Details and scores not empty=0, empty=5' do
        expect(weights['change_impact_description']).to eq(16)
        groups = field_conditions['change_impact_description']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_not_empty' }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_empty' }['score']).to eq(5)
      end

      it 'assigns weight 10 to Change roll-out plan and scores not empty=0, empty=10' do
        expect(weights['change_plan_description']).to eq(10)
        groups = field_conditions['change_plan_description']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_not_empty' }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_empty' }['score']).to eq(10)
      end

      it 'assigns weight 15 to Change backout plan and scores not empty=0, empty=10' do
        expect(weights['backout_plan_description']).to eq(15)
        groups = field_conditions['backout_plan_description']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_not_empty' }['score']).to eq(0)
        expect(groups.find { |g| g['conditions'].first['operator'] == 'is_empty' }['score']).to eq(10)
      end

      it 'assigns weight 13 to Overlapping Blackout Window and scores selected=10, not selected=0' do
        expect(weights['wf_blackout_window']).to eq(13)
        groups = field_conditions['wf_blackout_window']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['value'] == true }['score']).to eq(10)
        expect(groups.find { |g| g['conditions'].first['value'] == false }['score']).to eq(0)
      end

      it 'assigns weight 15 to Approval and scores includes=10, Requested=6, Approved=0' do
        expect(weights['approval_status']).to eq(15)
        groups = field_conditions['approval_status']['condition_groups']
        expect(groups.find { |g| g['conditions'].first['operator'] == 'includes' }['score']).to eq(10)
        expect(groups.find { |g| g['conditions'].first['value'] == '0' }['score']).to eq(6)
        expect(groups.find { |g| g['conditions'].first['value'] == '1' }['score']).to eq(0)
      end

      it 'assigns weight 10 to Group and scores empty=10' do
        expect(weights['group_id']).to eq(10)
        groups = field_conditions['group_id']['condition_groups']
        expect(groups.size).to eq(1)
        expect(groups.first['conditions'].first['operator']).to eq('is_empty')
        expect(groups.first['score']).to eq(10)
      end

      it 'assigns weight 10 to Agent and scores empty=10' do
        expect(weights['owner_id']).to eq(10)
        groups = field_conditions['owner_id']['condition_groups']
        expect(groups.size).to eq(1)
        expect(groups.first['conditions'].first['operator']).to eq('is_empty')
        expect(groups.first['score']).to eq(10)
      end
    end

    context 'guard clauses' do
      it 'does not seed when itsm_change_risk_mgmt flag is disabled' do
        allow(account).to receive(:itsm_change_risk_mgmt?).and_return(false)
        expect { seeder.seed }.not_to change { RiskProfiles::RiskProfile.count }
      end

      it 'does not seed for sandbox accounts' do
        allow(account).to receive(:sandbox_account?).and_return(true)
        expect { seeder.seed }.not_to change { RiskProfiles::RiskProfile.count }
      end

      it 'does not seed for cloned accounts' do
        allow(account).to receive(:cloned_account?).and_return(true)
        expect { seeder.seed }.not_to change { RiskProfiles::RiskProfile.count }
      end

      it 'does not seed for non-primary workspace' do
        allow(workspace).to receive(:primary?).and_return(false)
        expect { seeder.seed }.not_to change { RiskProfiles::RiskProfile.count }
      end

      it 'does not seed when current_workspace is nil' do
        allow(seeder).to receive(:current_workspace).and_return(nil)
        expect { seeder.seed }.not_to change { RiskProfiles::RiskProfile.count }
      end
    end

    context 'initialize defaults' do
      it 'defaults workspace_id to current_workspace display_id' do
        allow(Workspace).to receive(:current).and_return(workspace)
        instance = described_class.new
        expect(instance.workspace_id).to eq(workspace.display_id)
      end

      it 'defaults workspace_id to nil when current_workspace is nil' do
        allow(Workspace).to receive(:current).and_return(nil)
        instance = described_class.new
        expect(instance.workspace_id).to be_nil
      end
    end

    context 'idempotency' do
      it 'does not create duplicates when called twice' do
        seeder.seed
        expect { described_class.new.seed }.not_to change { RiskProfiles::RiskProfile.count }
      end

      it 'does not create duplicate policies when called twice' do
        seeder.seed
        expect do
          described_class.new.seed
        end.not_to change {
          Policy::Change::RiskPolicy.unscoped.where(account_id: account.id).count
        }
      end
    end
  end

  describe '.call' do
    it 'invokes seed via the class method' do
      expect_any_instance_of(described_class).to receive(:seed).once
      described_class.call
    end
  end
end
