# frozen_string_literal: true
require_relative '../../../spec_helper'

RSpec.describe IntelligentAssignment::Policy, type: :model do

  include IntelligentAssignment::PolicyHelper

  describe 'return active and inactive policies' do
    before_all do
      @assignment_policy = create_assignment_policy(assignment_policy_parameter)
    end
    it 'should return active policy' do
      active_policy = Workspace.current.assignment_policies.active.first
      expect(active_policy.active).to eq(true)
    end

    it 'should return inactive policy' do
      active_policy = Workspace.current.assignment_policies.active.first
      active_policy.active = false
      active_policy.save
      expect(active_policy.active).to eq(false)
    end

    it 'should return policies in order by position' do
      5.times { create_assignment_policy }
      all_policies = Workspace.current.assignment_policies.all_policies
      positions = []
      all_policies.each { |policy| positions << policy.position }
      expect(positions).to eq(positions.sort)
    end

    it 'should return data' do
      data = {
        assignment_config: { availability: true, load_score: 70, skill_score: 30 },
        conditions: {
          all: [
            { name: 'priority', operator: 'is', value: '1', evaluate_on: 'ticket' }
          ]
        }
      }

      policy = create_assignment_policy(data: data)
      expect(policy.data.deep_symbolize_keys).to eq(data)
    end
  end

  describe 'load_weight' do
    context 'when load_score is present in data' do
      it 'returns the load_score value' do
        policy = create_assignment_policy(assignment_policy_parameter)
        expect(policy.load_weight).to eq(0.7)
      end
    end
  end

  describe 'skill_weight' do
    context 'when skill_score is present in data' do
      it 'returns the skill_score value' do
        allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
        allow(FreddyConfigs).to receive(:agent_skill_routing_enabled?).and_return(true)
        policy = create_assignment_policy(assignment_policy_parameter)
        expect(policy.skill_weight).to eq(0.3)
      end
      it 'returns the skill_score value if flag is disable' do
        allow_any_instance_of(Account).to receive(:itsm_irp_agent_skills?).and_return(false)
        policy = create_assignment_policy(assignment_policy_parameter)
        expect(policy.skill_weight).to eq(0.0)
      end
    end
  end

  describe 'availability' do
    it 'returns availability value from assignment_config' do
      policy_data = {
        assignment_config: { availability: true, load_score: 70, skill_score: 30 },
        conditions: {}
      }
      policy = create_assignment_policy(data: policy_data)
      expect(policy.availability).to eq(true)
    end
  end

  describe 'assign_to_all_agents?' do
    it 'returns true when availability is false' do
      policy_data = {
        assignment_config: { availability: false, load_score: 70, skill_score: 30 },
        conditions: {}
      }
      policy = create_assignment_policy(data: policy_data)
      expect(policy.assign_to_all_agents?).to eq(true)
    end
  end

  describe 'assign_to_available_agents?' do
    it 'returns true when availability is true' do
      policy_data = {
        assignment_config: { availability: true, load_score: 70, skill_score: 30 },
        conditions: {}
      }
      policy = create_assignment_policy(data: policy_data)
      expect(policy.assign_to_available_agents?).to eq(true)
    end
  end

  describe 'max_rules' do
    it 'returns nil when count is not max' do
      policy_data = {
        assignment_config: { availability: true, load_score: 70, skill_score: 30 },
        conditions: {}
      }

      policy = create_assignment_policy(data: policy_data)
      expect(policy.max_rules).to eq(nil)
    end
  end

  context 'when policy count reaches max' do
    let(:workspace) { Workspace.current }
    let(:account) { Account.current }

    it 'adds error to base when workspace context is present' do
      allow(Workspace).to receive(:current).and_return(workspace)
      allow(workspace).to receive_message_chain(:assignment_policies, :count)
      .and_return(IntelligentAssignment::Public::Constants::MAX_POLICIES)
      policy_data = {
        assignment_config: { availability: true, load_score: 70, skill_score: 30 },
        conditions: {}
      }
      policy = create_assignment_policy(data: policy_data)
      policy.max_rules
      expect(policy.errors[:base]).to include(
       I18n.t('activerecord.errors.models.assignment_policy.max_limit_reached',  module_type: I18n.t("modules.#{policy.module_type}"))
      )
    end

    it 'adds error to base when workspace context is not available' do
      allow(Workspace).to receive(:current).and_return(nil)
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive_message_chain(:assignment_policies, :count)
      .and_return(IntelligentAssignment::Public::Constants::MAX_POLICIES)

      policy_data = {
        assignment_config: { availability: true, load_score: 70, skill_score: 30 },
        conditions: {}
      }
      policy = create_assignment_policy(data: policy_data)
      policy.max_rules
      expect(policy.errors[:base]).to include(
       I18n.t('activerecord.errors.models.assignment_policy.max_limit_reached',  module_type: I18n.t("modules.#{policy.module_type}"))
      )
    end
  end

  describe '#set_audit_fields' do
    before do
      User.first.make_current
      @uid = User.first.id
      @policy = create_assignment_policy(assignment_policy_parameter)
    end

    it 'sets created_by and updated_by for new records' do
      expect(@policy.created_by).to eq(@uid)
      expect(@policy.updated_by).to eq(@uid)
    end

    it 'sets updated_by for old records without changing created_by' do
      User.last.make_current
      expect { @policy.update!(active: false) }.to change { @policy.reload.updated_by }.to(User.last.id)
      expect(@policy.created_by).to eq(@uid)
    end
  end
end
