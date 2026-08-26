# frozen_string_literal: true
module Csat
  RSpec.describe FixtureWorker, type: :worker do
    describe '#perform' do
      let(:args) { { workspace_id: Workspace.primary_workspace_display_id } }

      it 'calls the fixture' do
        expect(TransactionalFixtureService).to receive(:new).with(params: args).and_call_original
        expect_any_instance_of(TransactionalFixtureService).to receive(:call)
        expect(ScheduledFixtureService).to receive(:new).with(params: args).and_call_original
        expect_any_instance_of(ScheduledFixtureService).to receive(:call)
        described_class.new.perform(args)
      end

      it 'calls only transactional fixture - non enterprise/pro account' do
        allow_any_instance_of(Subscription).to receive(:plan_name).and_return(SubscriptionPlan::SUBSCRIPTION_PLANS[:starter])
        expect_any_instance_of(TransactionalFixtureService).to receive(:call)
        expect_any_instance_of(ScheduledFixtureService).to_not receive(:call)
        described_class.new.perform(args)
      end
    end
  end
end
