# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::RemoveTfsConfigFieldsService, type: :unit do
  let(:account) { Account.fetch_by_id(1) }
  let(:subscription) { account.subscription }

  describe '#call' do
    context 'when tfs_unification? is true' do
      before { allow_any_instance_of(Account).to receive(:tfs_unification?).and_return(true) }

      it 'does not save when subscription plan is not ML TFS Pro' do
        enterprise_id = SubscriptionPlan::SUBSCRIPTION_PLAN_NAME_BY_ID.key('Enterprise')
        allow(subscription).to receive(:subscription_plan_id).and_return(enterprise_id)
        expect(Config).not_to receive(:ml_tfs)

        described_class.new(subscription).call
      end

      it 'strips forest-plan fields from ml_tfs config, saves, and pushes destroy events on ML TFS Pro plan' do
        pro_id = SubscriptionPlan::ML_TFS_PRO_PLAN.keys.first
        removable_field = Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN.first
        allow(subscription).to receive(:subscription_plan_id).and_return(pro_id)
        config_data = {
          fields: [removable_field, 'category'],
          eligible_fields: [removable_field, 'category']
        }
        ml_tfs = double(config: config_data, save: true)
        allow(Config).to receive(:ml_tfs).and_return(ml_tfs)

        helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
        allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
        allow(helper).to receive(:push_tfs_field_destroy_events)

        described_class.new(subscription).call

        expect(ml_tfs).to have_received(:save)
        expect(config_data[:fields]).to eq(['category'])
        expect(config_data[:eligible_fields]).to eq(['category'])
        expect(helper).to have_received(:push_tfs_field_destroy_events).with(
          removed_fields: Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN
        )
      end

      it 'does not push central destroy events when config was not updated' do
        pro_id = SubscriptionPlan::ML_TFS_PRO_PLAN.keys.first
        allow(subscription).to receive(:subscription_plan_id).and_return(pro_id)
        config_data = { fields: %w[category], eligible_fields: %w[category] }
        ml_tfs = double(config: config_data, save: true)
        allow(Config).to receive(:ml_tfs).and_return(ml_tfs)

        helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
        allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
        allow(helper).to receive(:push_tfs_field_destroy_events)

        described_class.new(subscription).call

        expect(ml_tfs).not_to have_received(:save)
        expect(helper).not_to have_received(:push_tfs_field_destroy_events)
      end
    end

    context 'when tfs_unification? is false' do
      it 'does not push destroy events after save when unification flag is off' do
        pro_id = SubscriptionPlan::ML_TFS_PRO_PLAN.keys.first
        removable_field = Helpdesk::MlTicketFieldSuggester::TICKET_FIELDS_FOR_FOREST_PLAN.first
        account = instance_double(Account, tfs_unification?: false, tfs_enabled?: true)
        subscription = instance_double(Subscription, account: account, subscription_plan_id: pro_id)
        config_data = {
          fields: [removable_field, 'category'],
          eligible_fields: [removable_field, 'category']
        }
        ml_tfs = double(config: config_data, save: true)
        allow(Config).to receive(:ml_tfs).and_return(ml_tfs)

        helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
        allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
        allow(helper).to receive(:push_tfs_field_destroy_events)

        described_class.new(subscription).call

        expect(ml_tfs).to have_received(:save)
        expect(helper).not_to have_received(:push_tfs_field_destroy_events)
      end
    end
  end
end
