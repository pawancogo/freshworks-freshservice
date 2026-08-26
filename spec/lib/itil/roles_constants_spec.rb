# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::RolesConstants, type: :lib do
  describe 'CHANGE_RISK_PRIVILEGES' do
    subject { described_class::CHANGE_RISK_PRIVILEGES }

    it 'is frozen' do
      expect(subject).to be_frozen
    end

    it 'contains exactly 4 categories' do
      expect(subject.keys).to match_array([:policies, :profiles, :threshold, :survey])
    end

    describe ':policies category' do
      it 'contains 4 privileges' do
        expect(subject[:policies].size).to eq(4)
      end

      it 'has correct privileges' do
        expect(subject[:policies]).to eq(%w[
          view_change_risk_policies
          create_change_risk_policies
          edit_change_risk_policies
          delete_change_risk_policies
        ])
      end
    end

    describe ':profiles category' do
      it 'contains 4 privileges' do
        expect(subject[:profiles].size).to eq(4)
      end

      it 'has correct privileges' do
        expect(subject[:profiles]).to eq(%w[
          view_change_risk_profiles
          create_change_risk_profiles
          edit_change_risk_profiles
          delete_change_risk_profiles
        ])
      end
    end

    describe ':threshold category' do
      it 'contains 2 privileges' do
        expect(subject[:threshold].size).to eq(2)
      end

      it 'has correct privileges' do
        expect(subject[:threshold]).to eq(%w[view_change_risk_level edit_change_risk_level])
      end
    end

    describe ':survey category' do
      it 'contains 4 privileges' do
        expect(subject[:survey].size).to eq(4)
      end

      it 'has correct privileges (view/create/edit/delete change risk survey)' do
        expect(subject[:survey]).to eq(%w[
          view_change_risk_survey
          create_change_risk_survey
          edit_change_risk_survey
          delete_change_risk_survey
        ])
      end
    end

    describe 'total privilege count' do
      it 'has 14 total privileges' do
        total = subject.values.flatten.size
        expect(total).to eq(14)
      end
    end

    describe 'Phase 1 vs Phase 2 privileges' do
      it 'has 10 Phase 1 privileges (non-survey)' do
        phase1_privileges = subject[:policies] + subject[:profiles] + subject[:threshold]
        expect(phase1_privileges.size).to eq(10)
      end

      it 'has 4 Phase 2 privileges (survey)' do
        phase2_privileges = subject[:survey]
        expect(phase2_privileges.size).to eq(4)
      end
    end
  end

  describe 'CHANGE_RISK_SURVEY_AGENT_PRIVILEGES' do
    subject { described_class::CHANGE_RISK_SURVEY_AGENT_PRIVILEGES }

    it 'contains exactly 5 agent survey privileges' do
      expect(subject.size).to eq(5)
    end

    it 'has correct privilege names' do
      expect(subject).to eq(%w[
        cr_survey_ask_expert
        cr_survey_fill_for_others
        cr_survey_manage_settings
        cr_survey_cancel_requested
        cr_survey_retrigger
      ])
    end
  end

  describe 'CHANGE_RISK_SURVEY_IT_AGENT_PRIVILEGES_SYM' do
    subject { described_class::CHANGE_RISK_SURVEY_IT_AGENT_PRIVILEGES_SYM }

    it 'contains exactly 3 IT Agent survey privileges as symbols' do
      expect(subject).to eq(%i[
        cr_survey_ask_expert
        cr_survey_fill_for_others
        cr_survey_manage_settings
      ])
    end

    it 'is a subset of CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM' do
      expect(described_class::CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM).to include(*subject)
    end

    it 'is included in IT_AGENT' do
      expect(described_class::IT_AGENT).to include(*subject)
    end
  end

  describe 'CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM' do
    subject { described_class::CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_SYM }

    it 'contains exactly 5 agent survey privileges as symbols' do
      expect(subject).to eq(%i[
        cr_survey_ask_expert
        cr_survey_fill_for_others
        cr_survey_manage_settings
        cr_survey_cancel_requested
        cr_survey_retrigger
      ])
    end

    it 'is included in CHANGE_MANAGER' do
      expect(described_class::CHANGE_MANAGER).to include(*subject)
    end
  end

  describe 'ROLES_WITH_CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_BY_DEFAULT' do
    subject { described_class::ROLES_WITH_CHANGE_RISK_SURVEY_AGENT_PRIVILEGES_BY_DEFAULT }

    it 'includes IT Supervisor, Change Manager, and IT Agent role names' do
      expect(subject).to include(described_class::IT_SUPERVISOR_ROLE_NAME)
      expect(subject).to include(described_class::CHANGE_MANAGER_ROLE_NAME)
      expect(subject).to include(described_class::IT_AGENT_ROLE_NAME)
    end

    it 'contains exactly 3 role names' do
      expect(subject.size).to eq(3)
    end
  end

  describe 'ACCOUNT_ADMIN_ESM' do
    subject { described_class::ACCOUNT_ADMIN_ESM }

    it 'includes all change risk policies privileges' do
      expect(subject).to include(:view_change_risk_policies)
      expect(subject).to include(:create_change_risk_policies)
      expect(subject).to include(:edit_change_risk_policies)
      expect(subject).to include(:delete_change_risk_policies)
    end

    it 'includes all change risk profiles privileges' do
      expect(subject).to include(:view_change_risk_profiles)
      expect(subject).to include(:create_change_risk_profiles)
      expect(subject).to include(:edit_change_risk_profiles)
      expect(subject).to include(:delete_change_risk_profiles)
    end

    it 'includes all risk threshold privileges' do
      expect(subject).to include(:view_change_risk_level)
      expect(subject).to include(:edit_change_risk_level)
    end

    it 'includes all change risk survey privileges' do
      expect(subject).to include(:view_change_risk_survey)
      expect(subject).to include(:create_change_risk_survey)
      expect(subject).to include(:edit_change_risk_survey)
      expect(subject).to include(:delete_change_risk_survey)
    end
  end

  describe 'WORKSPACE_ADMIN_PRIVILEGES' do
    subject { described_class::WORKSPACE_ADMIN_PRIVILEGES }

    it 'includes change risk policies, profiles, threshold, and survey privileges' do
      change_risk_privileges = subject.select { |p| p.to_s.include?('risk') }
      expect(change_risk_privileges.size).to eq(14)
    end
  end
end
