# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Policy::Change::RiskPolicy, type: :model do
  include Policy::RiskPolicyHelper

  before_all do
    @policy = create_risk_policy(risk_policy_params(active: true))
    @inactive_policy = create_risk_policy(risk_policy_params(active: false, position: nil))
  end

  describe 'default_scope' do
    it 'scopes to change module and risk_policy type' do
      expect(described_class.where(id: @policy.id)).to exist
    end
  end

  describe 'Policy::Concerns::BasePolicy' do
    it 'is included on the model' do
      expect(described_class.included_modules).to include(Policy::Concerns::BasePolicy)
    end

    describe '#title' do
      it 'aliases name' do
        policy = create_risk_policy(risk_policy_params(name: 'policy_title'))
        expect(policy.title).to eq('policy_title')
        expect(policy.title).to eq(policy.name)
      end
    end

    describe '#condition_data and #action_data when policy_detail is absent' do
      it 'returns empty hashes before policy_detail is built' do
        policy = described_class.new(
          name: "readers_#{SecureRandom.hex(4)}",
          module_type: :change,
          policy_type: :risk_policy,
          status: :published,
          active: true,
          position: 1,
          account_id: Account.current.id,
          workspace_id: Workspace.current.display_id
        )
        policy.association(:policy_detail).reset

        expect(policy.policy_detail).to be_nil
        expect(policy.condition_data).to eq({})
        expect(policy.action_data).to eq({})
      end
    end

    describe '#condition_data= and #action_data=' do
      it 'builds policy_detail when missing and persists values on save' do
        policy = described_class.new(
          name: "writers_#{SecureRandom.hex(4)}",
          module_type: :change,
          policy_type: :risk_policy,
          status: :published,
          active: true,
          position: 1,
          account_id: Account.current.id,
          workspace_id: Workspace.current.display_id
        )
        expect(policy.policy_detail).to be_nil

        policy.condition_data = { all: [{ name: 'status', value: '2' }] }
        policy.action_data = { risk_profile_id: 42 }

        expect(policy.policy_detail).to be_present
        policy.save!(validate: false)
        policy.reload

        expect(policy.condition_data[:all].first[:name]).to eq('status')
        expect(policy.action_data[:risk_profile_id]).to eq(42)
      end

      it 'assigns through to an existing policy_detail' do
        policy = create_risk_policy(risk_policy_params)
        policy.condition_data = { all: [{ name: 'priority', value: '1' }] }
        policy.action_data = { risk_profile_id: 99 }
        policy.save!(validate: false)
        policy.reload

        expect(policy.condition_data[:all].first[:name]).to eq('priority')
        expect(policy.action_data[:risk_profile_id]).to eq(99)
      end
    end

    describe 'draft before_validation (#enforce_draft_constraints)' do
      it 'forces inactive and clears position when status is draft' do
        policy = described_class.new(
          name: "draft_constraints_#{SecureRandom.hex(4)}",
          module_type: :change,
          policy_type: :risk_policy,
          status: :draft,
          active: true,
          position: 15,
          account_id: Account.current.id,
          workspace_id: Workspace.current.display_id
        )
        policy.valid?
        expect(policy).to be_draft
        expect(policy.active).to be(false)
        expect(policy.position).to be_nil
      end
    end

    describe '.search_by_name' do
      it 'filters by name when a search term is present' do
        token = "search_token_#{SecureRandom.hex(6)}"
        target = create_risk_policy(risk_policy_params(name: token))
        create_risk_policy(risk_policy_params(name: "other_#{SecureRandom.hex(4)}"))

        found = described_class.unscoped.search_by_name(token)
        expect(found.map(&:id)).to eq([target.id])
      end
    end

    describe 'scopes from BasePolicy' do
      let!(:published_active) { create_risk_policy(risk_policy_params(active: true, name: "scope_active_#{SecureRandom.hex(4)}")) }

      it 'scopes .active to non-deleted active records' do
        expect(described_class.unscoped.active).to include(published_active)
      end

      it 'scopes .standalone to rows without a published parent id' do
        expect(described_class.unscoped.standalone).to include(published_active)
      end

      it 'scopes .not_deleted' do
        expect(described_class.unscoped.not_deleted).to include(published_active)
      end

      it 'scopes .inactive to non-deleted inactive records' do
        inactive = create_risk_policy(risk_policy_params(active: false, position: nil))
        expect(described_class.unscoped.inactive).to include(inactive)
        expect(described_class.unscoped.active).not_to include(inactive)
      end
    end
  end

  describe '#risk_profile_id' do
    it 'reads from action_data' do
      policy = create_risk_policy(risk_policy_params(action_data: { risk_assessment_sources: { risk_profile: { id: 42 } } }))
      expect(policy.risk_profile_id).to eq(42)
    end

    it 'returns nil when key is absent' do
      policy = create_risk_policy(risk_policy_params(action_data: { risk_assessment_sources: { survey: { id: 'abc' } } }))
      expect(policy.risk_profile_id).to be_nil
    end
  end

  describe '#survey_id' do
    it 'reads from action_data' do
      policy = create_risk_policy(risk_policy_params(action_data: { risk_assessment_sources: { survey: { id: 'abc-123' } } }))
      expect(policy.survey_id).to eq('abc-123')
    end
  end

  describe '#risk_assessment_config' do
    it 'returns risk_assessment_sources from action_data' do
      config = @policy.risk_assessment_config
      expect(config).to be_a(Hash)
      expect(config[:risk_profile][:enabled]).to be(true)
      expect(config[:risk_profile][:weight]).to eq(70)
    end

    it 'returns empty hash when risk_assessment_sources is absent' do
      policy = create_risk_policy(risk_policy_params(action_data: {}))
      expect(policy.risk_assessment_config).to eq({})
    end
  end

  describe '#weightage_distribution' do
    it 'returns weightable_distribution from action_data' do
      policy = create_risk_policy(risk_policy_params(action_data: { weightable_distribution: 1 }))
      expect(policy.weightage_distribution).to eq(1)
    end

    it 'returns empty hash when weightable_distribution is absent' do
      policy = create_risk_policy(risk_policy_params(action_data: {}))
      expect(policy.weightage_distribution).to eq({})
    end
  end

  describe '#highest_severity?' do
    it 'returns true when weightage_distribution matches highest_severity constant' do
      policy = create_risk_policy(risk_policy_params(
        action_data: { weightable_distribution: described_class::WEIGHTAGE_DISTRIBUTION[:highest_severity] }
      ))
      expect(policy.highest_severity?).to be(true)
    end

    it 'returns false when weightage_distribution does not match' do
      policy = create_risk_policy(risk_policy_params(
        action_data: { weightable_distribution: described_class::WEIGHTAGE_DISTRIBUTION[:weightage_distribution] }
      ))
      expect(policy.highest_severity?).to be(false)
    end
  end

  describe '.by_module_type' do
    it 'filters by module_type' do
      result = described_class.by_module_type(:change)
      expect(result).to include(@policy)
    end
  end

  describe '.by_policy_type' do
    it 'filters by policy_type' do
      result = described_class.by_policy_type(:risk_policy)
      expect(result).to include(@policy)
    end
  end

  describe '.by_module_and_policy_type' do
    it 'filters by both' do
      result = described_class.by_module_and_policy_type(:change, :risk_policy)
      expect(result).to include(@policy)
    end
  end

  describe '#condition_data' do
    it 'returns data from policy_detail' do
      expect(@policy.condition_data).to be_a(HashWithIndifferentAccess)
    end

    it 'returns empty hash when policy_detail has no condition_data' do
      policy = create_risk_policy(risk_policy_params)
      policy.policy_detail.update_column(:condition_data, nil)
      expect(policy.reload.condition_data).to eq({})
    end
  end

  describe '#action_data' do
    it 'returns data from policy_detail' do
      expect(@policy.action_data).to be_a(HashWithIndifferentAccess)
    end

    it 'returns empty hash when policy_detail has no action_data' do
      policy = create_risk_policy(risk_policy_params)
      policy.policy_detail.update_column(:action_data, nil)
      expect(policy.reload.action_data).to eq({})
    end
  end

  describe 'condition_data and action_data assignment' do
    it 'routes assign_attributes to policy_detail so sandbox import can set both on the policy' do
      policy = create_risk_policy(risk_policy_params)
      policy.assign_attributes(
        condition_data: { all: [{ name: 'priority', value: '1', operator: 'is' }] },
        action_data: { risk_profile_id: 9, risk_assessment_sources: {} }
      )
      policy.save!
      policy.reload
      expect(policy.condition_data[:all].first[:name]).to eq('priority')
      expect(policy.action_data[:risk_profile_id]).to eq(9)
    end
  end

  describe '#active?' do
    it 'returns true when active and not deleted' do
      expect(@policy.active?).to be(true)
    end

    it 'returns false when deleted' do
      policy = create_risk_policy(risk_policy_params(active: true))
      policy.update_column(:deleted, true)
      expect(policy.reload.active?).to be(false)
    end

    it 'returns false when inactive' do
      expect(@inactive_policy.active?).to be(false)
    end
  end

  describe '#soft_delete!' do
    it 'marks as deleted and inactive' do
      policy = create_risk_policy(risk_policy_params(active: true))
      policy.soft_delete!
      policy.reload
      expect(policy.deleted).to be(true)
      expect(policy.active).to be(false)
    end
  end

  describe '#set_default_position' do
    it 'assigns next position when position is nil on create' do
      existing = create_risk_policy(risk_policy_params(position: 5))
      new_policy = described_class.new(
        name: "position_test_#{SecureRandom.hex(4)}",
        module_type: :change,
        policy_type: :risk_policy,
        status: :published,
        active: true,
        position: nil,
        account_id: Account.current.id,
        workspace_id: Workspace.current.display_id
      )
      new_policy.save!
      expect(new_policy.position).to be >= existing.position
    end
  end

  describe '#ensure_policy_detail' do
    it 'builds policy_detail automatically when missing' do
      policy = described_class.new(
        name: "detail_test_#{SecureRandom.hex(4)}",
        module_type: :change,
        policy_type: :risk_policy,
        status: :published,
        active: true,
        position: 1,
        account_id: Account.current.id,
        workspace_id: Workspace.current.display_id
      )
      policy.save!
      expect(policy.policy_detail).to be_present
    end
  end

  describe 'instance management sync' do
    describe '#config_module_type' do
      it 'maps to ChangeRiskPolicyConfiguration' do
        expect(@policy.config_module_type).to eq('ChangeRiskPolicyConfiguration')
      end
    end

    it 'includes InstanceConfiguration::Publisher for sandbox SDK sync' do
      expect(described_class.included_modules).to include(InstanceConfiguration::Publisher)
    end

    describe '#resolved_risk_profile_id_for_im' do
      it 'prefers top-level risk_profile_id' do
        policy = create_risk_policy(
          risk_policy_params(action_data: { 'risk_profile_id' => 99, 'risk_assessment_sources' => { 'risk_profile' => { 'id' => 1 } } })
        )
        expect(policy.resolved_risk_profile_id_for_im).to eq(99)
      end

      it 'falls back to risk_assessment_sources.risk_profile.id' do
        policy = create_risk_policy(
          risk_policy_params(action_data: { 'risk_assessment_sources' => { 'risk_profile' => { 'id' => 42, 'enabled' => true } } })
        )
        expect(policy.resolved_risk_profile_id_for_im).to eq(42)
      end

      it 'returns nil when risk_assessment_sources is missing and risk_profile_id is absent' do
        policy = create_risk_policy(
          risk_policy_params(action_data: { 'weightable_distribution' => 1 })
        )
        expect(policy.resolved_risk_profile_id_for_im).to be_nil
      end

      it 'returns nil when risk_profile entry has no id' do
        policy = create_risk_policy(
          risk_policy_params(action_data: { 'risk_assessment_sources' => { 'risk_profile' => { 'enabled' => true } } })
        )
        expect(policy.resolved_risk_profile_id_for_im).to be_nil
      end
    end

    describe '#referenced_risk_profile_for_im_dependencies' do
      it 'returns the risk profile when referenced (active)' do
        ws_id = Workspace.current.display_id
        profile = RiskProfiles::RiskProfile.create!(
          account_id: Account.current.id,
          workspace_id: ws_id,
          name: "im_parent_#{SecureRandom.hex(4)}",
          module_type: :change,
          status: :active,
          config: { 'type' => 1, 'weightage_distribution' => { 'subject' => '100' } },
          score_conditions: { 'field_conditions' => {} }
        )
        policy = create_risk_policy(
          risk_policy_params(workspace_id: ws_id, action_data: { 'risk_profile_id' => profile.id })
        )
        expect(policy.referenced_risk_profile_for_im_dependencies).to eq(profile)
        expect(policy.im_parent).to eq(profile)
      end

      it 'returns the draft risk profile when referenced' do
        ws_id = Workspace.current.display_id
        profile = RiskProfiles::RiskProfile.create!(
          account_id: Account.current.id,
          workspace_id: ws_id,
          name: "im_parent_draft_#{SecureRandom.hex(4)}",
          module_type: :change,
          status: :draft,
          config: { 'type' => 1, 'weightage_distribution' => { 'subject' => '100' } },
          score_conditions: { 'field_conditions' => {} }
        )
        policy = create_risk_policy(
          risk_policy_params(workspace_id: ws_id, action_data: { 'risk_profile_id' => profile.id })
        )
        expect(policy.referenced_risk_profile_for_im_dependencies).to eq(profile)
        expect(policy.im_parent).to eq(profile)
      end

      it 'returns nil when risk_profile_id does not match a profile in the workspace' do
        ws_id = Workspace.current.display_id
        bogus_id = (RiskProfiles::RiskProfile.where(account_id: Account.current.id).maximum(:id) || 0) + 50_000_000
        policy = create_risk_policy(
          risk_policy_params(workspace_id: ws_id, action_data: { 'risk_profile_id' => bogus_id })
        )
        expect(policy.referenced_risk_profile_for_im_dependencies).to be_nil
      ensure
        policy&.destroy
      end

      it 'returns nil when the referenced profile is deleted' do
        ws_id = Workspace.current.display_id
        profile = RiskProfiles::RiskProfile.create!(
          account_id: Account.current.id,
          workspace_id: ws_id,
          name: "im_parent_del_#{SecureRandom.hex(4)}",
          module_type: :change,
          status: :active,
          config: { 'type' => 1, 'weightage_distribution' => { 'subject' => '100' } },
          score_conditions: { 'field_conditions' => {} }
        )
        profile.update_column(:deleted, true)
        policy = create_risk_policy(
          risk_policy_params(workspace_id: ws_id, action_data: { 'risk_profile_id' => profile.id })
        )
        expect(policy.referenced_risk_profile_for_im_dependencies).to be_nil
      ensure
        policy&.destroy
        profile&.destroy
      end
    end

    describe '#imc_configuration_name and #imc_api_name_base_column' do
      it 'uses ChangeRiskPolicyConfiguration and the policy name for IM api name' do
        expect(@policy.imc_configuration_name).to eq('ChangeRiskPolicyConfiguration')
        expect(@policy.imc_api_name_base_column).to eq(@policy.name)
      end
    end
  end
end
