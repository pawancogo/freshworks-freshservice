# frozen_string_literal: true

require_relative '../../../../spec_helper'

RSpec.describe Policy::Change::RiskPolicyDelegator, type: :validation do
  include Policy::RiskPolicyHelper

  let(:scoper) { double_scoper }

  let(:mock_obj) do
    double('RiskPolicyRecord',
      name: Faker::Lorem.word,
      module_type: :change,
      policy_type: :risk_policy,
      id: 1,
      published_policy_id: nil
    )
  end

  # create/update/publish also run validate_risk_assessment_sources_presence, validate_source_entries,
  # and validate_weight_distribution; empty params: {} is invalid for those actions.
  def params_with_risk_profile_id_blank_and_survey_fallback
    h = ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity]
    {
      action_data: {
        weightable_distribution: h,
        risk_assessment_sources: {
          risk_profile: { enabled: false, weight: 1 },
          survey: { enabled: true, id: 'default-survey', weight: 1 }
        }
      }
    }
  end

  def action_data_with_profile_only(profile_id)
    h = ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity]
    {
      action_data: {
        weightable_distribution: h,
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: profile_id, weight: 1 },
          survey: { enabled: false, weight: 1 }
        }
      }
    }
  end

  def params_with_survey_id_blank_and_risk_profile_fallback
    h = ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity]
    {
      action_data: {
        weightable_distribution: h,
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 1, weight: 1 },
          survey: { enabled: false, weight: 1 }
        }
      }
    }
  end

  def action_data_with_survey_only(survey_id)
    h = ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity]
    {
      action_data: {
        weightable_distribution: h,
        risk_assessment_sources: {
          risk_profile: { enabled: false, weight: 1 },
          survey: { enabled: true, id: survey_id, weight: 1 }
        }
      }
    }
  end

  # Missing weightable_distribution: fails create/update/publish (validate_weight_distribution) but
  # is allowed for draft (those validations are not run on draft).
  def action_data_without_weightable_distribution
    {
      action_data: {
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 1, weight: 1 },
          survey: { enabled: false, weight: 1 }
        }
      }
    }
  end

  # enabled: true with no :id would fail validate_source_entries on create/update/publish.
  def action_data_risk_enabled_without_id
    h = ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:weightage_distribution]
    {
      action_data: {
        weightable_distribution: h,
        risk_assessment_sources: {
          risk_profile: { enabled: true, weight: 30 },
          survey: { enabled: false, weight: 40 }
        }
      }
    }
  end

  # weightage_distribution requires weights summing to 100 on create/update/publish.
  def action_data_weightage_weights_sum_invalid
    wd = ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:weightage_distribution]
    {
      action_data: {
        weightable_distribution: wd,
        risk_assessment_sources: {
          risk_profile: { enabled: true, id: 1, weight: 30 },
          survey: { enabled: true, id: 'survey-w', weight: 20 }
        }
      }
    }
  end

  describe 'draft_create and draft_update' do
    let(:profile_scope) { double('ProfileScope') }
    let(:published_scope) { double('PublishedScope') }
    let(:workspace) { double('Workspace', change_risk_profiles: profile_scope) }

    before do
      allow(profile_scope).to receive(:published).and_return(published_scope)
    end

    %i[draft_create draft_update].each do |draft_action|
      it "is valid with empty params (skips sources/entries/weight rules required for create/update/publish) on #{draft_action}" do
        obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: draft_action, workspace: workspace, params: {}))
        expect(obj.valid?(draft_action)).to be(true)
      end

      it "allows incomplete action_data without weightable_distribution on #{draft_action}" do
        allow(published_scope).to receive(:find_by).and_return(double('RiskProfile'))
        obj = described_class.new(
          mock_obj,
          delegator_options(scoper: scoper, action: draft_action, workspace: workspace, params: action_data_without_weightable_distribution)
        )
        expect(obj.valid?(draft_action)).to be(true)
        expect(obj.errors[:action_data]).to be_empty
      end
    end

    %i[draft_create draft_update].each do |draft_action|
      it "passes with risk_profile enabled: true and no id (validate_source_entries only runs for create/update/publish) on #{draft_action}" do
        obj = described_class.new(
          mock_obj,
          delegator_options(scoper: scoper, action: draft_action, workspace: workspace, params: action_data_risk_enabled_without_id)
        )
        expect(obj.valid?(draft_action)).to be(true)
        expect(obj.errors[:action_data]).to be_empty
      end

      it "passes with weightage_distribution and enabled weights that do not sum to 100 on #{draft_action}" do
        allow(published_scope).to receive(:find_by).and_return(double('RiskProfile'))
        allow(Change::RiskSurveyService).to receive(:call)
          .with(action: :show, params: { survey_id: 'survey-w' })
          .and_return({ survey: { 'id' => 'survey-w' } })

        obj = described_class.new(
          mock_obj,
          delegator_options(scoper: scoper, action: draft_action, workspace: workspace, params: action_data_weightage_weights_sum_invalid)
        )
        expect(obj.valid?(draft_action)).to be(true)
        expect(obj.errors[:action_data]).to be_empty
      end
    end

    it 'rejects :create when risk_profile is enabled: true but id is missing' do
      obj = described_class.new(
        mock_obj,
        delegator_options(scoper: scoper, action: :create, workspace: workspace, params: action_data_risk_enabled_without_id)
      )
      expect(obj.valid?(:create)).to be(false)
      expect(obj.errors[:action_data]).to be_present
    end

    it 'rejects :update when weightage_distribution and weights do not total 100' do
      allow(published_scope).to receive(:find_by).and_return(double('RiskProfile'))
      allow(Change::RiskSurveyService).to receive(:call)
        .with(action: :show, params: { survey_id: 'survey-w' })
        .and_return({ survey: { 'id' => 'survey-w' } })

      obj = described_class.new(
        mock_obj,
        delegator_options(scoper: scoper, action: :update, workspace: workspace, params: action_data_weightage_weights_sum_invalid)
      )
      expect(obj.valid?(:update)).to be(false)
      expect(obj.errors[:action_data]).to be_present
    end

    it 'rejects empty params on :create (requires risk_assessment_sources and related rules)' do
      obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: :create, workspace: workspace, params: {}))
      expect(obj.valid?(:create)).to be(false)
      expect(obj.errors[:action_data]).to be_present
    end

    it 'rejects incomplete action_data without weightable_distribution on :update' do
      allow(published_scope).to receive(:find_by).and_return(double('RiskProfile'))
      obj = described_class.new(
        mock_obj,
        delegator_options(scoper: scoper, action: :update, workspace: workspace, params: action_data_without_weightable_distribution)
      )
      expect(obj.valid?(:update)).to be(false)
      expect(obj.errors[:action_data]).to be_present
    end
  end

  describe 'risk_profile_id validation' do
    let(:profile_scope) { double('ProfileScope') }
    let(:published_scope) { double('PublishedScope') }
    let(:workspace) { double('Workspace', change_risk_profiles: profile_scope) }

    before do
      allow(profile_scope).to receive(:published).and_return(published_scope)
      allow(Change::RiskSurveyService).to receive(:call)
        .with(action: :show, params: { survey_id: 'default-survey' })
        .and_return({ survey: { 'id' => 'default-survey' } })
    end

    %i[create update draft_create draft_update publish].each do |action|
      context "on #{action}" do
        it 'is valid when risk_profile_id is blank' do
          obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: action, workspace: workspace, params: params_with_risk_profile_id_blank_and_survey_fallback))
          expect(obj.valid?(action)).to be(true)
        end

        it 'is valid when risk_profile_id exists and is published' do
          allow(published_scope).to receive(:find_by).and_return(double('RiskProfile'))
          obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: action, workspace: workspace, params: action_data_with_profile_only(10)))
          expect(obj.valid?(action)).to be(true)
        end

        it 'is invalid when risk_profile_id does not exist' do
          allow(published_scope).to receive(:find_by).and_return(nil)
          obj = described_class.new(mock_obj, delegator_options(scoper: scoper, action: action, workspace: workspace, params: action_data_with_profile_only(999)))
          expect(obj.valid?(action)).to be(false)
          expect(obj.errors[:risk_profile_id]).to be_present
        end
      end
    end
  end

  describe 'survey_id validation' do
    let(:profile_scope) { double('ProfileScope') }
    let(:published_scope) { double('PublishedScope') }
    let(:workspace) { double('Workspace', change_risk_profiles: profile_scope) }
    let(:policy_record) { FactoryBot.build(:risk_policy) }

    before do
      allow(profile_scope).to receive(:published).and_return(published_scope)
      allow(published_scope).to receive(:find_by).and_return(double('RiskProfile'))
    end

    %i[create update draft_create draft_update publish].each do |action|
      context "on #{action}" do
        it 'is valid when survey_id is blank' do
          obj = described_class.new(policy_record, delegator_options(scoper: scoper, action: action, workspace: workspace, params: params_with_survey_id_blank_and_risk_profile_fallback))
          expect(obj.valid?(action)).to be(true)
        end

        it 'is valid when survey exists (show returns survey body)' do
          allow(Change::RiskSurveyService).to receive(:call)
            .with(action: :show, params: { survey_id: 'survey-1' })
            .and_return({ survey: { 'id' => 'survey-1', 'name' => 'Test' } })

          obj = described_class.new(policy_record, delegator_options(scoper: scoper, action: action, workspace: workspace, params: action_data_with_survey_only('survey-1')))
          expect(obj.valid?(action)).to be(true)
        end

        it 'is invalid when survey does not exist (show returns success: false)' do
          allow(Change::RiskSurveyService).to receive(:call)
            .with(action: :show, params: { survey_id: 'nonexistent' })
            .and_return({ success: false })

          obj = described_class.new(policy_record, delegator_options(scoper: scoper, action: action, workspace: workspace, params: action_data_with_survey_only('nonexistent')))
          expect(obj.valid?(action)).to be(false)
          expect(obj.errors[:survey_id]).to be_present
        end
      end
    end
  end

  # Weight rules live on RiskPolicyDelegator (not Policy::Policies::Change::RiskPolicy::Validation)
  describe 'validate_weight_distribution' do
    let(:profile_scope) { double('ProfileScope') }
    let(:published_scope) { double('PublishedScope') }
    let(:workspace) { double('Workspace', change_risk_profiles: profile_scope) }

    before do
      allow(profile_scope).to receive(:published).and_return(published_scope)
      allow(published_scope).to receive(:find_by).and_return(double('RiskProfile'))
      allow(Change::RiskSurveyService).to receive(:call)
        .with(action: :show, params: { survey_id: 'abc' })
        .and_return({ survey: { 'id' => 'abc' } })
    end

    def weight_distribution_delegator(action_data)
      described_class.new(
        mock_obj,
        delegator_options(scoper: scoper, action: :create, workspace: workspace, params: { action_data: action_data })
      )
    end

    context 'when weightable_distribution is weightage_distribution' do
      context 'with valid weights summing to 100' do
        it 'is valid' do
          action_data = {
            weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:weightage_distribution],
            risk_assessment_sources: {
              risk_profile: { enabled: true, id: 1, weight: 70 },
              survey: { enabled: true, id: 'abc', weight: 30 }
            }
          }
          delegator = weight_distribution_delegator(action_data)
          delegator.valid?(:create)
          expect(delegator.errors.added?(:action_data, :weighted_distribution_weight_error)).to be(false)
        end
      end

      context 'with weights not summing to 100' do
        it 'adds weighted_distribution_weight_error' do
          action_data = {
            weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:weightage_distribution],
            risk_assessment_sources: {
              risk_profile: { enabled: true, id: 1, weight: 60 },
              survey: { enabled: true, id: 'abc', weight: 20 }
            }
          }
          delegator = weight_distribution_delegator(action_data)
          delegator.valid?(:create)
          expect(delegator.errors.added?(:action_data, :weighted_distribution_weight_error)).to be(true)
        end
      end
    end

    context 'when weightable_distribution is highest_severity' do
      context 'with all weights equal to 1' do
        it 'is valid' do
          action_data = {
            weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity],
            risk_assessment_sources: {
              risk_profile: { enabled: true, id: 1, weight: 1 },
              survey: { enabled: true, id: 'abc', weight: 1 }
            }
          }
          delegator = weight_distribution_delegator(action_data)
          delegator.valid?(:create)
          expect(delegator.errors.added?(:action_data, :highest_severity_weight_error)).to be(false)
        end
      end

      context 'with weights not equal to 1' do
        it 'adds highest_severity_weight_error' do
          action_data = {
            weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity],
            risk_assessment_sources: {
              risk_profile: { enabled: true, id: 1, weight: 1.5 },
              survey: { enabled: true, id: 'abc', weight: 1.5 }
            }
          }
          delegator = weight_distribution_delegator(action_data)
          delegator.valid?(:create)
          expect(delegator.errors.added?(:action_data, :highest_severity_weight_error)).to be(true)
        end
      end
    end

    context 'when weightable_distribution is an unrecognized value' do
      it 'adds invalid_weightable_distribution error' do
        action_data = {
          weightable_distribution: 999,
          risk_assessment_sources: {
            risk_profile: { enabled: true, id: 1, weight: 50 },
            survey: { enabled: true, id: 'abc', weight: 50 }
          }
        }
        delegator = weight_distribution_delegator(action_data)
        delegator.valid?(:create)
        expect(delegator.errors.added?(:action_data, :invalid_weightable_distribution)).to be(true)
      end
    end
  end
end
