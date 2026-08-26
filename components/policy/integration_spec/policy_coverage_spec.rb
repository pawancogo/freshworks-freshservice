# frozen_string_literal: true

require_relative '../../../spec/integration_spec_helper'
require_relative '../../policy/spec/helpers/policy/risk_policy_helper'

RSpec.describe 'Policy coverage', type: :model do
  include IntegrationTestHelpers
  include Policy::RiskPolicyHelper

  before_all do
    @account = make_account_current
    Workspace.primary_workspace&.make_current
    admin_role = @account.roles.account_admin_role
    @agent_user = @account.users.joins(:user_roles).where(user_roles: { role_id: admin_role.id }).first
    @agent_user ||= add_test_agent(@account, role: admin_role.id)
    @agent_user.make_current
  end

  describe 'RiskPolicy model methods' do
    it 'returns risk_profile_id and survey_id from action_data' do
      policy = create_risk_policy(risk_policy_params(
        action_data: {
          risk_assessment_sources: {
            risk_profile: { enabled: true, id: 1, weight: 70 },
            survey: { enabled: true, id: 1, weight: 30 }
          },
          risk_profile_id: 42,
          survey_id: 'srv-99'
        }
      ))
      policy.reload
      expect(policy.risk_profile_id).to eq(42)
      expect(policy.survey_id).to eq('srv-99')
    end

    it 'returns condition_data and action_data from policy_detail' do
      policy = create_risk_policy(risk_policy_params)
      policy.reload
      expect(policy.condition_data).to be_a(HashWithIndifferentAccess)
      expect(policy.action_data).to be_a(HashWithIndifferentAccess)
    end

    it 'returns empty hash when policy_detail is absent' do
      policy = create_risk_policy(risk_policy_params)
      policy.policy_detail.destroy
      policy.reload
      expect(policy.condition_data).to eq({})
      expect(policy.action_data).to eq({})
    end
  end

  describe 'PolicyDetail branch coverage' do
    it 'reads condition_data stored as JSON string' do
      policy = create_risk_policy(risk_policy_params)
      detail = policy.policy_detail
      detail.update_column(:condition_data, { all: [{ name: 'priority' }] }.to_json)
      detail.reload
      expect(detail.condition_data).to be_a(HashWithIndifferentAccess)
      expect(detail.condition_data[:all]).to be_present
    end

    it 'reads condition_data stored as non-string (Hash)' do
      policy = create_risk_policy(risk_policy_params)
      detail = policy.policy_detail
      detail[:condition_data] = { all: [{ name: 'priority' }] }
      expect(detail.condition_data).to be_a(HashWithIndifferentAccess)
    end

    it 'returns empty hash when condition_data is blank' do
      policy = create_risk_policy(risk_policy_params)
      detail = policy.policy_detail
      detail.update_column(:condition_data, nil)
      detail.reload
      expect(detail.condition_data).to eq({})
    end

    it 'reads action_data stored as JSON string' do
      policy = create_risk_policy(risk_policy_params)
      detail = policy.policy_detail
      detail.update_column(:action_data, { risk_profile_id: 1 }.to_json)
      detail.reload
      expect(detail.action_data).to be_a(HashWithIndifferentAccess)
      expect(detail.action_data[:risk_profile_id]).to eq(1)
    end

    it 'reads action_data stored as non-string (Hash)' do
      policy = create_risk_policy(risk_policy_params)
      detail = policy.policy_detail
      detail[:action_data] = { risk_profile_id: 1 }
      expect(detail.action_data).to be_a(HashWithIndifferentAccess)
    end

    it 'returns empty hash when action_data is blank' do
      policy = create_risk_policy(risk_policy_params)
      detail = policy.policy_detail
      detail.update_column(:action_data, nil)
      detail.reload
      expect(detail.action_data).to eq({})
    end

    it 'sets action_data from a String value' do
      policy = create_risk_policy(risk_policy_params)
      detail = policy.policy_detail
      json_str = { risk_profile_id: 5 }.to_json
      detail.action_data = json_str
      expect(detail[:action_data]).to eq(json_str)
    end

    it 'sets action_data from a Hash value' do
      policy = create_risk_policy(risk_policy_params)
      detail = policy.policy_detail
      detail.action_data = { risk_profile_id: 5 }
      expect(detail[:action_data]).to eq({ risk_profile_id: 5 }.to_json)
    end
  end

  describe 'BasePolicy scope branch coverage' do
    it 'scopes by_module_type with value filters records' do
      policy = create_risk_policy(risk_policy_params)
      result = Policy::Change::RiskPolicy.unscoped.by_module_type(:change)
      expect(result).to include(policy)
    end

    it 'scopes by_module_type with nil returns all' do
      policy = create_risk_policy(risk_policy_params)
      result = Policy::Change::RiskPolicy.unscoped.by_module_type(nil)
      expect(result).to include(policy)
    end

    it 'scopes by_policy_type with value filters records' do
      policy = create_risk_policy(risk_policy_params)
      result = Policy::Change::RiskPolicy.unscoped.by_policy_type(:risk_policy)
      expect(result).to include(policy)
    end

    it 'scopes by_policy_type with nil returns all' do
      policy = create_risk_policy(risk_policy_params)
      result = Policy::Change::RiskPolicy.unscoped.by_policy_type(nil)
      expect(result).to include(policy)
    end

    it 'scopes by_module_and_policy_type with values filters records' do
      policy = create_risk_policy(risk_policy_params)
      result = Policy::Change::RiskPolicy.unscoped.by_module_and_policy_type(:change, :risk_policy)
      expect(result).to include(policy)
    end

    it 'scopes by_module_and_policy_type with nil returns all' do
      policy = create_risk_policy(risk_policy_params)
      result = Policy::Change::RiskPolicy.unscoped.by_module_and_policy_type(nil, nil)
      expect(result).to include(policy)
    end
  end

  describe 'BaseContract coverage' do
    let(:base_contract) { Policy::Contracts::BaseContract.new }
    let(:risk_contract) { Policy::Contracts::Change::RiskPolicyContract.new }

    it 'raises NotImplementedError for abstract methods' do
      expect { base_contract.module_type }.to raise_error(NotImplementedError)
      expect { base_contract.policy_type }.to raise_error(NotImplementedError)
      expect { base_contract.scoper(double) }.to raise_error(NotImplementedError)
      expect { base_contract.policy_model_class }.to raise_error(NotImplementedError)
    end

    it 'returns base defaults for permitted_params, blueprint, max_policies' do
      expect(base_contract.permitted_params).to eq(Policy::Contracts::BaseContract::BASE_PERMITTED_PARAMS)
      expect(base_contract.blueprint).to eq(::Policy::PolicyBlueprint)
      expect(base_contract.max_policies).to eq(200)
    end

    it 'returns associated_models' do
      expect(base_contract.associated_models).to eq(%i[policy_detail draft_policy])
    end

    it 'returns a BaseValidation from validator_for' do
      validator = base_contract.validator_for({ name: 'T', policy_type: :x })
      expect(validator).to be_a(::Policy::Policies::BaseValidation)
    end

    it 'returns a PolicyDelegator from base delegator_for' do
      ws = double('Workspace', policies: double('Scope'))
      concrete = Class.new(Policy::Contracts::BaseContract) do
        define_method(:module_type) { :change }
        define_method(:policy_type) { :test }
        define_method(:scoper) { |w| w.policies }
      end.new
      delegator = concrete.delegator_for(double('Policy'), action: :create, workspace: ws)
      expect(delegator).to be_a(::Policy::PolicyDelegator)
    end

    it 'builds a policy with created_by and updated_by' do
      ws = Workspace.current
      policy = risk_contract.build_policy({}, ws)
      expect(policy.created_by).to eq(User.current&.id)
      expect(policy.updated_by).to eq(User.current&.id)
      expect(policy.policy_detail).to be_present
    end

    describe '#apply_filters branch coverage' do
      let(:scope) { Policy::Change::RiskPolicy.unscoped.not_deleted }

      it 'filters by active when present' do
        create_risk_policy(risk_policy_params(active: true))
        result = risk_contract.apply_filters(scope, { active: 'true' })
        expect(result).to all(have_attributes(active: true))
      end

      it 'skips active filter when nil' do
        result = risk_contract.apply_filters(scope, { active: nil })
        expect(result).to eq(scope)
      end

      it 'filters by is_default when present' do
        result = risk_contract.apply_filters(scope, { is_default: 'false' })
        expect(result).to all(have_attributes(is_default: false))
      end

      it 'skips is_default filter when nil' do
        result = risk_contract.apply_filters(scope, { is_default: nil })
        expect(result).to eq(scope)
      end
    end

    describe '#assign_attributes branch coverage' do
      it 'uses default active=true when key absent' do
        policy = risk_contract.build_policy({}, Workspace.current)
        risk_contract.assign_attributes(policy, { name: 'No Active Key', description: 'test' })
        expect(policy.active).to be(true)
      end

      it 'uses provided active when key present' do
        policy = risk_contract.build_policy({}, Workspace.current)
        risk_contract.assign_attributes(policy, { name: 'Has Active', active: false })
        expect(policy.active).to be(false)
      end

      it 'uses default is_default=false when key absent' do
        policy = risk_contract.build_policy({}, Workspace.current)
        risk_contract.assign_attributes(policy, { name: 'No Default Key' })
        expect(policy.is_default).to eq(false).or eq(0)
      end

      it 'uses provided is_default when key present' do
        policy = risk_contract.build_policy({}, Workspace.current)
        risk_contract.assign_attributes(policy, { name: 'Has Default', is_default: true })
        expect(policy.is_default).to eq(true).or eq(1)
      end

      it 'assigns condition_data and action_data when present' do
        policy = risk_contract.build_policy({}, Workspace.current)
        risk_contract.assign_attributes(policy, {
          name: 'With Data',
          condition_data: { all: [{ name: 'priority' }] },
          action_data: { risk_profile_id: 1 }
        })
        expect(policy.policy_detail.condition_data).to be_present
        expect(policy.policy_detail.action_data).to be_present
      end

      it 'skips condition_data and action_data when absent' do
        policy = risk_contract.build_policy({}, Workspace.current)
        risk_contract.assign_attributes(policy, { name: 'No Data' })
        expect(policy.policy_detail).to be_present
      end
    end

    describe '#assign_policy_detail policy_detail presence branch' do
      it 'uses existing policy_detail when present' do
        policy = risk_contract.build_policy({}, Workspace.current)
        existing_detail = policy.policy_detail
        risk_contract.assign_attributes(policy, { name: 'Existing Detail', condition_data: { all: [] } })
        expect(policy.policy_detail).to eq(existing_detail)
      end

      it 'builds new policy_detail when absent' do
        policy = risk_contract.policy_model_class.new(
          module_type: :change, policy_type: :risk_policy, status: :published,
          account_id: Account.current.id, workspace_id: Workspace.current.display_id
        )
        risk_contract.assign_attributes(policy, { name: 'New Detail', condition_data: { all: [] } })
        expect(policy.policy_detail).to be_present
      end
    end
  end
end
