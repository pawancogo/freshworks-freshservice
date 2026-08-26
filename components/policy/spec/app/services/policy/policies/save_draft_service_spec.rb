# frozen_string_literal: true

require 'spec_helper'
require_relative '../../../../helpers/policy/risk_policy_helper'

RSpec.describe Policy::Policies::SaveDraftService, type: :model do
  include Policy::RiskPolicyHelper

  let(:workspace) { double('Workspace', display_id: 1) }

  let(:validator) do
    v = double('Validator')
    allow(v).to receive(:valid?).and_return(true)
    v
  end

  let(:delegator) do
    d = double('Delegator')
    allow(d).to receive(:valid?).and_return(true)
    allow(d).to receive(:exclude_ids=)
    d
  end

  let(:contract) do
    c = double('Contract')
    allow(c).to receive(:assign_attributes)
    allow(c).to receive(:delegator_for).and_return(delegator)
    allow(c).to receive(:validator_for).and_return(validator)
    allow(c).to receive(:policy_model_class).and_return(policy_model_class)
    c
  end

  let(:policy_model_class) do
    klass = double('PolicyModelClass')
    allow(klass).to receive(:new).and_return(new_draft_record)
    klass
  end

  let(:new_draft_record) do
    record = double('NewDraftRecord', updated_by: nil)
    allow(record).to receive(:updated_by=)
    allow(record).to receive(:save).and_return(true)
    record
  end

  let(:params) { { name: 'Draft Policy', description: 'Draft desc' } }

  describe '#call' do
    context 'when item is already a draft' do
      let(:real_contract) { ::Policy::Contracts::Change::RiskPolicyContract.new }
      let(:risk_profile_record) do
        ::RiskProfiles::RiskProfile.create!(
          name: "SaveDraftService draft spec #{SecureRandom.hex(4)}",
          module_type: :change,
          status: :active,
          workspace_id: Workspace.primary_workspace_display_id,
          account_id: Account.current.id
        )
      end
      let(:published_parent) { create_risk_policy(risk_policy_params(name: "pub-#{SecureRandom.hex(4)}", status: :published, position: 1)) }
      let(:draft_item) do
        rp = risk_profile_record
        create_risk_policy(
          risk_policy_params(
            name: "draft-#{SecureRandom.hex(4)}",
            status: :draft,
            position: nil,
            published_policy_id: published_parent.id,
            workspace_id: published_parent.workspace_id,
            action_data: {
              weightable_distribution: ::Policy::Change::RiskPolicy::WEIGHTAGE_DISTRIBUTION[:highest_severity],
              risk_assessment_sources: {
                risk_profile: { enabled: true, id: rp.id, weight: 1 },
                survey: { enabled: false, weight: 1 }
              }
            }
          )
        )
      end
      let(:real_workspace) { Workspace.find_by!(display_id: draft_item.workspace_id) }
      # Without explicit action_data, risk_policy_params defaults to risk_profile id: 1, which breaks
      # RiskPolicyDelegator#validate_risk_profile_existence. Reuse the draft's stored action_data.
      let(:update_params) do
        risk_policy_params(
          name: "updated-draft-#{SecureRandom.hex(4)}",
          description: 'Updated via SaveDraftService',
          action_data: draft_item.action_data.deep_dup
        )
      end

      it 'updates the existing draft via UpdateService' do
        service = described_class.new(
          item: draft_item,
          params: update_params,
          contract: real_contract,
          workspace: real_workspace
        )
        new_name = update_params[:name]

        expect(service.call).to be_truthy
        expect(service.success?).to be true
        expect(service.response).to eq(draft_item)
        expect(draft_item.reload.name).to eq(new_name)
      end

      it 'returns failure when param validation fails' do
        invalid_params = update_params.merge(name: '')
        service = described_class.new(
          item: draft_item,
          params: invalid_params,
          contract: real_contract,
          workspace: real_workspace
        )

        expect(service.call).to be false
        expect(service.success?).to be false
      end
    end

    context 'when item is published and already has a draft' do
      let(:existing_draft) do
        record = double('ExistingDraft', id: 20, updated_by: nil)
        allow(record).to receive(:updated_by=)
        allow(record).to receive(:save).and_return(true)
        record
      end

      let(:item) do
        double('PublishedPolicy', id: 1, draft?: false, draft_policy: existing_draft)
      end

      it 'updates the existing draft rather than creating a new one' do
        expect(contract).to receive(:delegator_for)
          .with(existing_draft, action: :draft_update, workspace: workspace, params: params)
          .and_return(delegator)

        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)

        expect(service.call).to be_truthy
        expect(service.response).to eq(existing_draft)
      end
    end

    context 'when item is published and has no draft' do
      let(:item) do
        double('PublishedPolicy',
               id: 1, draft?: false, draft_policy: nil,
               module_type: 'change', policy_type: 'risk_policy',
               workspace_id: 1, account_id: 1)
      end

      before do
        allow(Account).to receive(:current).and_return(double('Account', id: 99))
        allow(User).to receive(:current).and_return(double('User', id: 42))
      end

      it 'builds a new draft linked to the published policy' do
        expect(policy_model_class).to receive(:new).with(
          module_type: 'change',
          policy_type: 'risk_policy',
          status: :draft,
          active: false,
          position: nil,
          workspace_id: 1,
          account_id: 99,
          published_policy_id: 1,
          created_by: 42,
          updated_by: 42
        ).and_return(new_draft_record)

        expect(contract).to receive(:delegator_for)
          .with(new_draft_record, action: :draft_create, workspace: workspace, params: params)
          .and_return(delegator)

        service = described_class.new(item: item, params: params, contract: contract, workspace: workspace)

        expect(service.call).to be_truthy
        expect(service.success?).to be(true)
      end
    end
  end
end
