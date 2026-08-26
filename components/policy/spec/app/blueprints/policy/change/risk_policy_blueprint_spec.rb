# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Policy::Change::RiskPolicyBlueprint, type: :blueprint do
  let(:base_policy_attrs) do
    {
      id: 1,
      name: 'Change risk policy',
      description: 'Desc',
      module_type: 'change',
      policy_type: 'risk_policy',
      workspace_id: 2,
      created_by: 10,
      updated_by: 11,
      created_at: Time.current,
      updated_at: Time.current,
      position: 1,
      active: true,
      is_default: false,
      status: 'published',
      api_name: 'change_risk_policy_1',
      published_policy_id: nil,
      condition_data: { 'all' => [] },
      action_data: {
        risk_assessment_sources: {
          risk_profile: { id: 7, enabled: true, weight: 50 }
        }
      }.with_indifferent_access,
      draft_policy: nil
    }
  end

  let(:policy) { double('Policy::Change::RiskPolicy', **base_policy_attrs) }

  describe '.policy_change_risk_profile_entity_dependencies' do
    it 'returns [] when the policy does not respond to action_data' do
      bare = Object.new
      expect(described_class.policy_change_risk_profile_entity_dependencies(bare)).to eq([])
    end

    it 'returns [] when there are no numeric risk profile references' do
      p = double(
        'Policy',
        action_data: { risk_assessment_sources: { risk_profile: { id: 'not-numeric' } } },
        account_id: 1,
        workspace_id: 2
      )
      expect(described_class.policy_change_risk_profile_entity_dependencies(p)).to eq([])
    end

    it 'collects risk_profile.id and risk_profile_id, uniqs, and renders EntityDependencyBlueprint for resolved profiles' do
      profile = instance_double(RiskProfiles::RiskProfile, id: 5)
      rendered = { configuration_name: 'ChangeRiskProfileConfiguration', api_name: 'rp_exported' }
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 5, account_id: 9).and_return(profile)
      allow(InstanceManagement::EntityDependencyBlueprint).to receive(:render_as_hash).with(profile).and_return(rendered)

      p = double(
        'Policy',
        action_data: {
          risk_assessment_sources: { risk_profile: { id: 5 } },
          risk_profile_id: 5
        },
        account_id: 9,
        workspace_id: 3
      )

      expect(described_class.policy_change_risk_profile_entity_dependencies(p)).to eq([rendered])
      expect(RiskProfiles::RiskProfile).to have_received(:find_by).once
    end

    it 'skips refs that do not resolve to a profile' do
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 99, account_id: 1).and_return(nil)
      allow(InstanceManagement::EntityDependencyBlueprint).to receive(:render_as_hash)

      p = double(
        'Policy',
        action_data: { risk_assessment_sources: { risk_profile: { id: 99 } } },
        account_id: 1,
        workspace_id: 2
      )

      expect(described_class.policy_change_risk_profile_entity_dependencies(p)).to eq([])
      expect(InstanceManagement::EntityDependencyBlueprint).not_to have_received(:render_as_hash)
    end
  end

  describe '.resolve_risk_profile_for_dependency' do
    it 'returns nil for non-numeric refs' do
      expect(described_class.send(:resolve_risk_profile_for_dependency, 'x12', 1, 2)).to be_nil
    end

    it 'returns nil for blank refs' do
      expect(described_class.send(:resolve_risk_profile_for_dependency, '', 1, 2)).to be_nil
    end

    it 'finds by numeric id and account_id' do
      profile = instance_double(RiskProfiles::RiskProfile)
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 3, account_id: 8).and_return(profile)
      expect(described_class.send(:resolve_risk_profile_for_dependency, '3', 8, 2)).to eq(profile)
    end
  end

  describe 'view :list_compact' do
    subject(:result) { described_class.render_as_hash(policy, view: :list_compact) }

    it 'includes only id, name, description, and position' do
      expect(result.keys).to match_array(%i[id name description position])
    end
  end

  describe 'view :central_skeleton' do
    subject(:result) { described_class.render_as_hash(policy, view: :central_skeleton) }

    it 'includes the central skeleton fields' do
      expect(result.keys).to match_array(
        %i[workspace_id id name module_type policy_type status api_name created_at updated_at]
      )
    end
  end

  describe 'view :central_heavy_fields' do
    subject(:result) { described_class.render_as_hash(policy, view: :central_heavy_fields) }

    it 'includes skeleton, heavy metadata, and policy detail payloads' do
      expect(result.keys).to match_array(
        %i[workspace_id id name module_type policy_type status api_name created_at updated_at description published_policy_id
           active position is_default condition_data action_data]
      )
    end
  end

  describe 'view :common' do
    subject(:result) { described_class.render_as_hash(policy, view: :common) }

    it 'includes standard metadata, detail fields, and draft_policy' do
      expect(result.keys).to include(
        :id, :name, :description, :module_type, :policy_type, :workspace_id,
        :condition_data, :action_data, :draft_policy
      )
    end
  end

  describe 'view :config_export' do
    let(:transformer) { instance_double(ChangeRiskPolicyTransformer, dependency_hash: {}) }

    before do
      allow(ChangeRiskPolicyTransformer).to receive(:new).and_return(transformer)
    end

    it 'includes export field keys and applies ChangeRiskPolicyTransformer' do
      allow(transformer).to receive(:transform) do |result_hash, object, *_|
        expect(object).to be(policy)
        result_hash.merge!(condition_data: { all: [] }, action_data: { exported: true })
        [result_hash, {}]
      end

      result = described_class.render_as_hash(policy, view: :config_export)

      # Declared fields plus keys the transformer adds in place before render completes.
      expect(result.keys).to match_array(
        %i[name description module_type policy_type position active is_default status api_name published_policy_id
           condition_data action_data]
      )
      expect(result[:condition_data]).to eq({ all: [] })
      expect(result[:action_data]).to eq({ exported: true })
      expect(transformer).to have_received(:transform)
    end
  end

  describe 'view :config_dependencies' do
    let(:profile) { instance_double(RiskProfiles::RiskProfile, id: 7) }
    let(:rendered_dep) { { configuration_name: 'ChangeRiskProfileConfiguration', api_name: 'rp_7' } }

    before do
      allow(RiskProfiles::RiskProfile).to receive(:find_by).with(id: 7, account_id: 1).and_return(profile)
      allow(InstanceManagement::EntityDependencyBlueprint).to receive(:render_as_hash).with(profile).and_return(rendered_dep)
    end

    it 'exposes flattened dependencies for resolved risk profiles' do
      p = double(
        'Policy',
        action_data: { risk_assessment_sources: { risk_profile: { id: 7 } } },
        account_id: 1,
        workspace_id: 2
      )

      result = described_class.render_as_hash(p, view: :config_dependencies)

      expect(result.keys).to eq([:dependencies])
      expect(result[:dependencies]).to eq([rendered_dep])
    end
  end
end
