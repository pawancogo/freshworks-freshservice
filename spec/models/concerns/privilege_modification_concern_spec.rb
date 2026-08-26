# frozen_string_literal: true

require 'rspec'
require 'rails_helper'

RSpec.describe 'PrivilegeModificationConcern', type: :model do
  let(:role) { Role.new(name: 'Test Role', privilege_list: [:view_agents]) }

  context 'helper methods' do

    describe '#privilege_added?' do
      it 'returns true when privilege is in new privileges' do
        old_privileges = [:view_agents]
        new_privileges = [:view_agents, :manage_agents]
        expect(role.safe_send(:privilege_added?, :manage_agents, old_privileges, new_privileges)).to be true
      end

      it 'returns false when privilege is not in new privileges' do
        old_privileges = [:view_agents, :manage_agents]
        new_privileges = [:view_agents]
        expect(role.safe_send(:privilege_added?, :manage_agents, old_privileges, new_privileges)).to be false
      end
    end

    describe '#privilege_removed?' do
      it 'returns true when privilege was in old privileges but not in new privileges' do
        old_privileges = [:view_agents, :manage_agents]
        new_privileges = [:view_agents]
        expect(role.safe_send(:privilege_removed?, :manage_agents, old_privileges, new_privileges)).to be true
      end

      it 'returns false when privilege is still in new privileges' do
        old_privileges = [:view_agents, :manage_agents]
        new_privileges = [:view_agents, :manage_agents]
        expect(role.safe_send(:privilege_removed?, :manage_agents, old_privileges, new_privileges)).to be false
      end

      it 'returns false when privilege was not in old privileges' do
        old_privileges = [:view_agents]
        new_privileges = [:view_agents]
        expect(role.safe_send(:privilege_removed?, :manage_agents, old_privileges, new_privileges)).to be false
      end
    end

    describe '#add_dependent_privileges' do
      it 'adds privileges when feature flag is disabled' do
        privileges = [:manage_agents]
        dependent_privileges_config = {
          itsm_agent_availability: [:request_for_absence_for_someone_else, :manage_agent_workschedule],
          route_iq: [:manage_agent_load]
        }

        allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
        allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)

        role.safe_send(:add_dependent_privileges, privileges, dependent_privileges_config)

        expected_privileges = [
          :manage_agents,
          :request_for_absence_for_someone_else,
          :manage_agent_workschedule,
          :manage_agent_load
        ]
        expect(privileges).to match_array(expected_privileges)
      end

      it 'does not add privileges when feature flag is enabled' do
        privileges = [:manage_agents]
        dependent_privileges_config = {
          itsm_agent_availability: [:request_for_absence_for_someone_else, :manage_agent_workschedule]
        }

        allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)

        role.safe_send(:add_dependent_privileges, privileges, dependent_privileges_config)

        expect(privileges).to eq([:manage_agents])
      end
    end

    describe '#remove_dependent_privileges' do
      it 'removes all dependent privileges regardless of feature flags' do
        privileges = [
          :manage_agents,
          :request_for_absence_for_someone_else,
          :manage_agent_workschedule,
          :manage_agent_load
        ]
        dependent_privileges_config = {
          itsm_agent_availability: [:request_for_absence_for_someone_else, :manage_agent_workschedule],
          route_iq: [:manage_agent_load]
        }

        role.safe_send(:remove_dependent_privileges, privileges, dependent_privileges_config)

        expect(privileges).to eq([:manage_agents])
      end
    end

    describe '#feature_flag_enabled?' do
      it 'returns true when itsm_agent_availability is enabled' do
        allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(true)
        expect(role.safe_send(:feature_flag_enabled?, :itsm_agent_availability)).to be true
      end

      it 'returns false when itsm_agent_availability is disabled' do
        allow_any_instance_of(Account).to receive(:itsm_agent_availability?).and_return(false)
        expect(role.safe_send(:feature_flag_enabled?, :itsm_agent_availability)).to be false
      end

      it 'returns true when route_iq is enabled' do
        allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(true)
        expect(role.safe_send(:feature_flag_enabled?, :route_iq)).to be true
      end

      it 'returns false when route_iq is disabled' do
        allow_any_instance_of(Account).to receive(:route_iq_enabled?).and_return(false)
        expect(role.safe_send(:feature_flag_enabled?, :route_iq)).to be false
      end

      it 'returns nil for unknown feature flag' do
        expect(role.safe_send(:feature_flag_enabled?, :unknown_flag)).to be_nil
      end
    end

    describe '#modify_privilege?' do
      it 'returns the redis value for the given flag' do
        redis_flag = Redis::RedisKeys::MODIFY_IRP_AGENT_MANAGEMENT_PRIVILEGES
        allow($redis_others).to receive(:get).with(redis_flag).and_return('true')
        expect(role.safe_send(:modify_privilege?, redis_flag)).to eq('true')
      end
    end

  end
end
