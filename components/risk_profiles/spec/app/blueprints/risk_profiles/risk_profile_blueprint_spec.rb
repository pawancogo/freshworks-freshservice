# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe RiskProfiles::RiskProfileBlueprint, type: :blueprint do
  let(:base_risk_profile_attrs) do
    {
      id: 1,
      name: 'Change risk profile',
      description: 'Desc',
      module_type: 'change',
      status: 'active',
      api_name: 'change_risk_profile_1',
      workspace_id: 2,
      config: { 'type' => 1 },
      score_conditions: { 'field_conditions' => {} },
      created_at: Time.current,
      updated_at: Time.current,
      published_risk_profile_id: nil,
      associated_policy_count: 3,
      draft_risk_profile: nil,
      workspace: workspace_obj
    }
  end

  let(:workspace_obj) do
    instance_double(
      Workspace,
      display_id: 2,
      name: 'WS',
      logo_id: nil,
      logo_icon: nil,
      logo_url: nil,
      state: 0
    )
  end

  let(:risk_profile) { double('RiskProfiles::RiskProfile', **base_risk_profile_attrs) }

  describe 'view :central_skeleton' do
    subject(:result) { described_class.render_as_hash(risk_profile, view: :central_skeleton) }

    it 'includes only central skeleton fields' do
      expect(result.keys).to match_array(%i[workspace_id id name module_type status api_name created_at updated_at])
    end
  end

  describe 'view :central_heavy_fields' do
    subject(:result) { described_class.render_as_hash(risk_profile, view: :central_heavy_fields) }

    it 'includes skeleton plus heavy metadata fields' do
      expect(result.keys).to match_array(
        %i[workspace_id id name module_type status api_name created_at updated_at description config score_conditions published_risk_profile_id]
      )
    end
  end

  describe 'view :central_associations' do
    subject(:result) { described_class.render_as_hash(risk_profile, view: :central_associations) }

    it 'embeds workspace using WorkspaceBlueprint :workspace_association field shape' do
      expect(result.keys).to eq([:workspace])
      # Shape matches WorkspaceBlueprint view :workspace_association (display_id → :id, logo_url → :workspace_logo).
      expect(result[:workspace]).to eq(
        id: 2,
        name: 'WS',
        logo_id: nil,
        logo_icon: nil,
        workspace_logo: nil,
        state: 0
      )
    end
  end

  describe 'view :detailed' do
    subject(:result) { described_class.render_as_hash(risk_profile, view: :detailed) }

    it 'includes full detail payload keys' do
      expect(result.keys).to match_array(
        %i[id name description module_type api_name config score_conditions created_at updated_at
           status workspace_id published_risk_profile_id associated_policy_count]
      )
    end
  end

  describe 'view :show' do
    it 'includes meta when render options include :meta' do
      meta = { score_fields: %w[impact urgency] }
      result = described_class.render_as_hash(risk_profile, view: :show, meta: meta, root: :risk_profile)

      # With `root:`, Blueprinter keeps `meta` as a sibling of the root key (not nested under the object).
      h = result.with_indifferent_access
      expect(h[:meta].deep_symbolize_keys).to eq(meta.deep_symbolize_keys)
      expect(h[:risk_profile]).to include(:id, :name)
      expect(h.keys.map(&:to_sym)).to include(:risk_profile, :meta)
    end

    it 'omits meta when :meta is not passed in options' do
      result = described_class.render_as_hash(risk_profile, view: :show)

      expect(result).not_to have_key(:meta)
    end
  end

  describe 'view :draft' do
    subject(:result) { described_class.render_as_hash(risk_profile, view: :draft) }

    it 'includes draft-oriented fields only' do
      expect(result.keys).to match_array(
        %i[id name description module_type status workspace_id published_risk_profile_id]
      )
    end
  end

  describe 'view :index' do
    let(:draft_profile) do
      double(
        'RiskProfiles::RiskProfile',
        id: 9,
        name: 'Draft copy',
        description: 'Draft desc',
        module_type: 'change',
        status: 'draft',
        workspace_id: 2,
        published_risk_profile_id: 1
      )
    end

    let(:risk_profile) { double('RiskProfiles::RiskProfile', **base_risk_profile_attrs.merge(draft_risk_profile: draft_profile)) }

    subject(:result) { described_class.render_as_hash(risk_profile, view: :index) }

    it 'includes index fields and nested draft_risk_profile' do
      expect(result.keys).to include(:draft_risk_profile, :id, :name, :config, :score_conditions)
      expect(result[:draft_risk_profile].keys).to match_array(
        %i[id name description module_type status workspace_id published_risk_profile_id]
      )
      expect(result[:draft_risk_profile][:id]).to eq(9)
    end
  end

  describe 'view :config_export' do
    let(:transformer) { instance_double(ChangeRiskProfileTransformer, dependency_hash: {}) }

    before do
      allow(ChangeRiskProfileTransformer).to receive(:new).and_return(transformer)
    end

    it 'includes export field keys and applies ChangeRiskProfileTransformer' do
      allow(transformer).to receive(:transform) do |result_hash, object, *_|
        expect(object).to be(risk_profile)
        result_hash[:score_conditions] = { exported: true }
        [result_hash, {}]
      end

      result = described_class.render_as_hash(risk_profile, view: :config_export)

      expect(result.keys).to match_array(
        %i[name description module_type api_name config score_conditions status published_risk_profile_id]
      )
      expect(result[:score_conditions]).to eq({ exported: true })
      expect(transformer).to have_received(:transform)
    end
  end

  describe 'view :config_dependencies' do
    subject(:result) { described_class.render_as_hash(risk_profile, view: :config_dependencies) }

    it 'exposes flattened dependencies (empty when profile has no dependency payload)' do
      expect(result.keys).to eq([:dependencies])
      expect(result[:dependencies]).to eq([])
    end
  end
end
