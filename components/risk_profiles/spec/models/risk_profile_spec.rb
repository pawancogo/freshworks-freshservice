# frozen_string_literal: true

require_relative '../spec_helper'
require 'sidekiq/testing'
require 'risk_profiles'
require Sla::Engine.root.join('spec/support/sla_policy_helper.rb')
require_relative '../../app/models/risk_profiles/risk_profile'

describe RiskProfiles::RiskProfile, type: :model do

  def default_risk_profile_attrs
    {
      name: Faker::Lorem.word,
      module_type: :change,
      workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,
      status: :active,
      config: { 'type' => 1, 'weightage_distribution' => { 'subject' => '30', 'status' => '70' } },
      score_conditions: {
        'field_conditions' => {
          'subject' => {
            'condition_groups' => [
              { 'match_type' => 'any', 'score' => 2, 'conditions' => [
                { 'name' => 'subject', 'operator' => 'contains', 'value' => 'test change',
                  'evaluate_on' => 'change', 'field_type' => 'default_subject' }
              ] }
            ]
          }
        }
      }
    }
  end

  def build_risk_profile(attrs = {})
    @account.risk_profiles.new(default_risk_profile_attrs.merge(attrs))
  end

  describe 'validations' do
    describe 'name' do
      it 'should not save when name is not present' do
        risk_profile = build_risk_profile(name: nil)
        expect(risk_profile.save).to be false
      end

      it 'should not save when name is empty string' do
        risk_profile = build_risk_profile(name: '')
        expect(risk_profile.save).to be false
      end

      it 'should save when name is present' do
        risk_profile = build_risk_profile(name: 'Test Risk Profile')
        expect(risk_profile.save).to be true
        expect(RiskProfiles::RiskProfile.find_by(id: risk_profile.id)).not_to be_nil
      end
    end

    describe 'config' do
      it 'should save when config is nil' do
        risk_profile = build_risk_profile(config: nil)
        expect(risk_profile.save).to be true
      end

      it 'should save with default value when config is invalid json text' do
        risk_profile = build_risk_profile(config: '{ "type" => 1 }')
        expect(risk_profile.save).to be true
      end
    end

    describe 'score_conditions' do
      it 'should save when score_conditions is nil' do
        risk_profile = build_risk_profile(score_conditions: nil)
        expect(risk_profile.save).to be true
      end

      it 'should save with default value when score_conditions is valid json string' do
        risk_profile = build_risk_profile(score_conditions: '{"field_conditions": {}}')
        expect(risk_profile.save).to be true
      end
    end

    describe 'module_type' do
      it 'should not save when module_type is not present' do
        risk_profile = build_risk_profile(module_type: nil)
        expect(risk_profile.save).to be false
      end

      it 'should save when module_type is valid' do
        risk_profile = build_risk_profile(module_type: :change)
        expect(risk_profile.save).to be true
      end
    end
  end

  describe '#config' do
    it 'parses JSON string when the raw column value is a String (JSON column read as String)' do
      profile = build_risk_profile.tap(&:save!)
      json_string = { 'type' => 1, 'weightage_distribution' => { 'subject' => 50 } }.to_json
      allow(profile).to receive(:[]).and_wrap_original do |method, key|
        (key.to_s == 'config') ? json_string : method.call(key)
      end

      expect(profile.config['type']).to eq(1)
      expect(profile.config['weightage_distribution']).to eq({ 'subject' => 50 })
    end
  end

  describe '#score_conditions' do
    it 'parses JSON string when the raw column value is a String (JSON column read as String)' do
      profile = build_risk_profile.tap(&:save!)
      json_string = { 'field_conditions' => { 'subject' => { 'condition_groups' => [] } } }.to_json
      allow(profile).to receive(:[]).and_wrap_original do |method, key|
        (key.to_s == 'score_conditions') ? json_string : method.call(key)
      end

      expect(profile.score_conditions['field_conditions']).to have_key('subject')
    end
  end

  describe 'callbacks' do
    describe 'api_name population (imc_populate_api_name)' do
      it 'sets api_name on create when not provided' do
        risk_profile = build_risk_profile(name: 'My Test Profile')
        risk_profile.save!
        expect(risk_profile.api_name).to be_present
      end

      it 'does not override api_name when already set' do
        risk_profile = build_risk_profile(name: 'My Test Profile', api_name: 'custom_api_name')
        risk_profile.save!
        expect(risk_profile.api_name).to eq('custom_api_name')
      end
    end
  end

  describe 'instance methods' do
    let(:risk_profile) do
      build_risk_profile(
        config: {
          'type' => 1,
          'weightage_distribution' => { 'priority' => 30, 'impact' => 70 }
        },
        score_conditions: {
          'field_conditions' => {
            'priority' => {
              'condition_groups' => [
                { 'score' => 10, 'conditions' => [] },
                { 'score' => 50, 'conditions' => [] }
              ]
            }
          }
        }
      ).tap(&:save!)
    end

    describe '#manual_weights?' do
      it 'returns true when config_type matches CONFIG_TYPE[:manual_weights]' do
        risk_profile.config = { 'type' => RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights], 'weightage_distribution' => { 'subject' => '30', 'status' => '70' } }
        expect(risk_profile.manual_weights?).to be true
      end

      it 'returns false when config_type does not match manual_weights' do
        risk_profile.config = { 'type' => RiskProfiles::Public::Constants::CONFIG_TYPE[:equal_weights], 'weightage_distribution' => { 'subject' => '30', 'status' => '70' } }
        expect(risk_profile.manual_weights?).to be false
      end
    end

    describe '#equal_weights?' do
      it 'returns true when config_type matches CONFIG_TYPE[:equal_weights]' do
        risk_profile.config = { 'type' => RiskProfiles::Public::Constants::CONFIG_TYPE[:equal_weights], 'weightage_distribution' => { 'subject' => '30', 'status' => '70' } }
        expect(risk_profile.equal_weights?).to be true
      end

      it 'returns false when config_type does not match equal_weights' do
        risk_profile.config = { 'type' => RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights], 'weightage_distribution' => { 'subject' => '30', 'status' => '70' } }
        expect(risk_profile.equal_weights?).to be false
      end
    end

    describe '#config_type' do
      it 'returns type value from config' do
        risk_profile.config = { 'type' => RiskProfiles::Public::Constants::CONFIG_TYPE[:equal_weights], 'weightage_distribution' => {} }
        expect(risk_profile.config_type).to eq(RiskProfiles::Public::Constants::CONFIG_TYPE[:equal_weights])
      end

      it 'defaults to CONFIG_TYPE[:manual_weights] when type key is missing' do
        risk_profile.config = { 'weightage_distribution' => {} }
        expect(risk_profile.config_type).to eq(RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights])
      end

      it 'defaults to CONFIG_TYPE[:manual_weights] when config is nil' do
        # Persisted NULL (setter would store JSON "null" via nil.to_json)
        risk_profile[:config] = nil
        expect(risk_profile.config_type).to eq(RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights])
      end
    end

    describe '#weightage_distribution' do
      it 'returns weightage_distribution from config' do
        risk_profile.config = { 'type' => 1, 'weightage_distribution' => { 'priority' => 50 } }
        expect(risk_profile.weightage_distribution).to eq({ 'priority' => 50 })
      end

      it 'returns empty hash when weightage_distribution key is missing' do
        risk_profile.config = { 'type' => 1 }
        expect(risk_profile.weightage_distribution).to eq({})
      end

      it 'returns empty hash when config is nil' do
        risk_profile[:config] = nil
        expect(risk_profile.weightage_distribution).to eq({})
      end
    end

    describe '#field_conditions' do
      it 'returns field_conditions from score_conditions' do
        expect(risk_profile.field_conditions).to have_key('priority')
      end

      it 'returns empty hash when not set' do
        risk_profile.score_conditions = {}
        expect(risk_profile.field_conditions).to eq({})
      end

      it 'returns empty hash when score_conditions is nil' do
        risk_profile[:score_conditions] = nil
        expect(risk_profile.field_conditions).to eq({})
      end
    end

    describe '#get_field_condition' do
      it 'returns condition for an existing field' do
        result = risk_profile.get_field_condition('priority')
        expect(result).to have_key('condition_groups')
      end

      it 'returns nil for a nonexistent field' do
        expect(risk_profile.get_field_condition('nonexistent')).to be_nil
      end
    end

    describe '#get_field_weight' do
      it 'returns integer weight for a field present in weightage_distribution' do
        expect(risk_profile.get_field_weight('priority')).to eq(30)
      end

      it 'returns nil when the field is absent' do
        expect(risk_profile.get_field_weight('missing_field')).to be_nil
      end
    end

    describe '#get_max_score_for_field' do
      it 'returns the maximum score across condition groups' do
        expect(risk_profile.get_max_score_for_field('priority')).to eq(50)
      end

      it 'returns 0 when the field has no conditions' do
        expect(risk_profile.get_max_score_for_field('nonexistent')).to eq(0)
      end

      it 'returns 0 when condition_groups is empty' do
        risk_profile.score_conditions = {
          'field_conditions' => {
            'empty_field' => { 'condition_groups' => [] }
          }
        }
        expect(risk_profile.get_max_score_for_field('empty_field')).to eq(0)
      end
    end

    describe '#check_model_changes?' do
      it 'returns true' do
        expect(risk_profile.check_model_changes?).to be true
      end
    end

    describe '#config_module_type' do
      it 'maps to ChangeRiskProfileConfiguration' do
        expect(risk_profile.config_module_type).to eq('ChangeRiskProfileConfiguration')
      end
    end

    describe '#imc_configuration_name' do
      it 'delegates to config_module_type' do
        expect(risk_profile.imc_configuration_name).to eq(risk_profile.config_module_type)
      end
    end

    describe '#imc_api_name_base_column' do
      it 'returns the profile name' do
        risk_profile.update!(name: 'Unique IM Name')
        expect(risk_profile.imc_api_name_base_column).to eq('Unique IM Name')
      end
    end
  end

  describe 'instance configuration / sandbox sync' do
    it 'includes InstanceConfiguration::Publisher' do
      expect(described_class.included_modules).to include(InstanceConfiguration::Publisher)
    end

    describe '#title' do
      it 'aliases name' do
        profile = build_risk_profile(name: 'Display Title')
        expect(profile.title).to eq('Display Title')
        profile.name = 'Updated'
        expect(profile.title).to eq('Updated')
      end
    end

    describe 'sandbox_data accessor' do
      it 'stores transient sandbox payload on the instance' do
        profile = build_risk_profile
        profile.sandbox_data = { 'import' => true }
        expect(profile.sandbox_data).to eq({ 'import' => true })
      end
    end
  end

  describe 'scopes' do
    before do
      @risk_profile = build_risk_profile(module_type: :change, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      @risk_profile.save!
    end

    describe '.by_workspace' do
      it 'returns profiles for specified workspace_id' do
        profiles = RiskProfiles::RiskProfile.by_workspace(Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
        expect(profiles).to include(@risk_profile)
      end
    end

    describe '.published' do
      it 'returns only active (published) profiles' do
        draft = build_risk_profile(name: "draft_#{SecureRandom.hex(4)}", status: :draft)
        draft.save!

        published = RiskProfiles::RiskProfile.published
        expect(published).to include(@risk_profile)
        expect(published).not_to include(draft)
      end
    end
  end
end
