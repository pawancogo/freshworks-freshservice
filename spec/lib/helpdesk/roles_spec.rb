# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Helpdesk::Roles do

  describe 'Role constant' do
    context 'when Redis key is set and removed' do
      it 'does not include ai priviledge when key is disabled' do
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::INSIGHTS_ROLE_FRICTION).and_return(false)
        Helpdesk::Roles.send(:remove_const, :BUSINESS_TEAM_SUPERVISOR) if Helpdesk::Roles.const_defined?(:BUSINESS_TEAM_SUPERVISOR)
        Itil::RolesConstants.send(:remove_const, :IT_SUPERVISOR) if Itil::RolesConstants.const_defined?(:IT_SUPERVISOR)
        load Rails.root.join('lib/itil/roles_constants.rb')
        load Rails.root.join('lib/helpdesk/roles.rb')
        expect(Helpdesk::Roles::BUSINESS_TEAM_SUPERVISOR).not_to include(:ai_freddy_insights)
        expect(Helpdesk::Roles::IT_SUPERVISOR).not_to include(:ai_freddy_insights)
        allow(BaseRedis).to receive(:key_exists?).with(Redis::RedisKeys::INSIGHTS_ROLE_FRICTION).and_return(true)
        Helpdesk::Roles.send(:remove_const, :BUSINESS_TEAM_SUPERVISOR) if Helpdesk::Roles.const_defined?(:BUSINESS_TEAM_SUPERVISOR)
        Itil::RolesConstants.send(:remove_const, :IT_SUPERVISOR) if Itil::RolesConstants.const_defined?(:IT_SUPERVISOR)
        load Rails.root.join('lib/itil/roles_constants.rb')
        load Rails.root.join('lib/helpdesk/roles.rb')
        expect(Helpdesk::Roles::BUSINESS_TEAM_SUPERVISOR).to include(:ai_freddy_insights)
        expect(Helpdesk::Roles::IT_SUPERVISOR).to include(:ai_freddy_insights)
      end
    end
  end

  describe 'ESM_ADMIN_PRIVILEGES' do
    subject { Helpdesk::Roles::ESM_ADMIN_PRIVILEGES }

    describe 'change risk management privileges' do
      it 'includes view_change_risk_policies' do
        expect(subject).to include('view_change_risk_policies')
      end

      it 'includes create_change_risk_policies' do
        expect(subject).to include('create_change_risk_policies')
      end

      it 'includes edit_change_risk_policies' do
        expect(subject).to include('edit_change_risk_policies')
      end

      it 'includes delete_change_risk_policies' do
        expect(subject).to include('delete_change_risk_policies')
      end

      it 'includes view_change_risk_profiles' do
        expect(subject).to include('view_change_risk_profiles')
      end

      it 'includes create_change_risk_profiles' do
        expect(subject).to include('create_change_risk_profiles')
      end

      it 'includes edit_change_risk_profiles' do
        expect(subject).to include('edit_change_risk_profiles')
      end

      it 'includes delete_change_risk_profiles' do
        expect(subject).to include('delete_change_risk_profiles')
      end

      it 'includes view_change_risk_level' do
        expect(subject).to include('view_change_risk_level')
      end

      it 'includes edit_change_risk_level' do
        expect(subject).to include('edit_change_risk_level')
      end

      it 'includes all 14 change risk privileges (policies, profiles, threshold, survey)' do
        change_risk_privileges = subject.select { |p| p.to_s.include?('risk') }
        expect(change_risk_privileges.size).to eq(14)
      end
    end
  end

  describe 'ADMINISTRATOR' do
    subject { Helpdesk::Roles::ADMINISTRATOR }

    describe 'change risk management privileges' do
      it 'includes view_change_risk_policies' do
        expect(subject).to include(:view_change_risk_policies)
      end

      it 'includes create_change_risk_policies' do
        expect(subject).to include(:create_change_risk_policies)
      end

      it 'includes edit_change_risk_policies' do
        expect(subject).to include(:edit_change_risk_policies)
      end

      it 'includes delete_change_risk_policies' do
        expect(subject).to include(:delete_change_risk_policies)
      end

      it 'includes view_change_risk_profiles' do
        expect(subject).to include(:view_change_risk_profiles)
      end

      it 'includes create_change_risk_profiles' do
        expect(subject).to include(:create_change_risk_profiles)
      end

      it 'includes edit_change_risk_profiles' do
        expect(subject).to include(:edit_change_risk_profiles)
      end

      it 'includes delete_change_risk_profiles' do
        expect(subject).to include(:delete_change_risk_profiles)
      end

      it 'includes view_change_risk_level' do
        expect(subject).to include(:view_change_risk_level)
      end

      it 'includes edit_change_risk_level' do
        expect(subject).to include(:edit_change_risk_level)
      end

      it 'includes view_change_risk_survey' do
        expect(subject).to include(:view_change_risk_survey)
      end

      it 'includes create_change_risk_survey' do
        expect(subject).to include(:create_change_risk_survey)
      end

      it 'includes edit_change_risk_survey' do
        expect(subject).to include(:edit_change_risk_survey)
      end

      it 'includes delete_change_risk_survey' do
        expect(subject).to include(:delete_change_risk_survey)
      end

      it 'includes all 14 change risk privileges (policies, profiles, threshold, survey)' do
        change_risk_privileges = subject.select { |p| p.to_s.include?('risk') }
        expect(change_risk_privileges.size).to eq(14)
      end
    end
  end

  describe 'assignment policy privileges for business agents' do
    let(:assignment_policy_privileges) do
      %i[
        view_assignment_policies
        create_assignment_policies
        edit_assignment_policies
        delete_assignment_policies
      ]
    end

    it 'includes assignment policy privileges in the business-agent allow list' do
      expect(BUSINESS_AGENT_PRIVILEGES_BY_NAME).to include(*assignment_policy_privileges)
    end
  end
end
