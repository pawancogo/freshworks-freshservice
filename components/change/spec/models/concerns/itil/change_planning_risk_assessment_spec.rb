# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Itil::ChangePlan, type: :model do
  include Itil::ChangeHelper

  before_all do
    ActsAsTenant.current_tenant = @account
    @requester = add_new_user(@account)
  end

  before { @requester.make_current }

  # Covers Itil::ChangePlanning#enqueue_change_risk_assessment_worker (after_commit when flag on/off)
  describe 'after_commit :enqueue_change_risk_assessment_worker' do
    let(:change) { create_change }
    let(:plan) do
      change.build_change_plan(
        description_html: '<p>plan body</p>',
        user_id: change.requester_id
      )
    end

    before do
      planning_field = double('PlanningField', name: 'change_plan', label: 'Rollout plan')
      allow(Account.current).to receive(:change_planning_fields_from_cache).and_return([planning_field])
      allow(change).to receive(:push_association_to_central).and_return(true)
      allow(change).to receive(:eligible_for_webhook?).and_return(false)
    end

    context 'when Account.current.itsm_change_risk_mgmt? is true' do
      before { allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(true) }

      it 'delegates to change.enqueue_risk_assessment_worker' do
        expect(change).to receive(:enqueue_risk_assessment_worker)
        plan.save!
      end
    end

    context 'when Account.current.itsm_change_risk_mgmt? is false' do
      before { allow(Account.current).to receive(:itsm_change_risk_mgmt?).and_return(false) }

      it 'does not enqueue risk assessment' do
        expect(change).not_to receive(:enqueue_risk_assessment_worker)
        plan.save!
      end
    end
  end
end
