# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Karafka::TimeTracking::TimeEntryService do
  let(:current_user) { create_dummy_customer }
  let!(:account) { current_user.account }
  let(:event) { 'some_event' }
  let(:payload) do
    {
      'model_properties' => {
        'workable_type' => workable_type,
        'workable_id' => 123,
        'user_id' => 789
      },
      'changes' => {
        'model_changes' => model_changes
      }
    }
  end
  let(:workable_type) { 'Helpdesk::Ticket' }
  let(:model_changes) { {} }
  let(:system_trigger) { false }
  subject(:service) { described_class.new(event: event, payload: payload) }

  before do
    allow(service).to receive(:system_trigger?).and_return(system_trigger)
    allow(User).to receive(:current).and_return(current_user)
    allow(service).to receive(:set_current_user).and_return(current_user)
    allow(service).to receive(:user_present?).with('workflow').and_return(true)
    allow(Account).to receive_message_chain(:current, :workflow_feature_enabled?).and_return(true)
  end

  context 'when workable_type is not "Helpdesk::Ticket"' do
    let(:workable_type) { 'Other::Model' }
    it 'calls enqueue_ticket_worker with nil changes' do
      expect(service).to receive(:enqueue_ticket_worker).with(nil, 123, 789, 'Helpdesk::Ticket')
      service.call
    end
  end

  context 'when model_changes is blank' do
    it 'calls enqueue_ticket_worker with nil changes' do
      expect(service).to receive(:enqueue_ticket_worker).with(nil, 123, 789, 'Helpdesk::Ticket')
      service.call
    end
  end

  context 'when time_spent change is nil' do
    let(:model_changes) { { 'time_spent' => nil } }

    it 'calls enqueue_ticket_worker with nil changes' do
      expect(service).to receive(:enqueue_ticket_worker).with(nil, 123, 789, 'Helpdesk::Ticket')
      service.call
    end
  end

  context 'when time_spent is nil to 0' do
    let(:model_changes) { { 'time_spent' => [nil, 0] } }

    it 'does not set time_sheet_action' do
      expect(service).to receive(:enqueue_ticket_worker).with({}, 123, 789, 'Helpdesk::Ticket')
      service.call
    end
  end

  context 'when time_spent is added (0 to 30)' do
    let(:model_changes) { { 'time_spent' => [0, 30] } }

    it 'enqueues job with "added" action' do
      expect(service).to receive(:enqueue_ticket_worker).with(hash_including(time_sheet_action: :added), 123, 789, 'Helpdesk::Ticket')
      service.call
    end
  end

  context 'when time_spent is added (nil to 30)' do
    let(:model_changes) { { 'time_spent' => [nil, 30] } }

    it 'enqueues job with "added" action' do
      expect(service).to receive(:enqueue_ticket_worker).with(hash_including(time_sheet_action: :added), 123, 789, 'Helpdesk::Ticket')
      service.call
    end
  end

  context 'when time_spent is updated (10 to 30)' do
    let(:model_changes) { { 'time_spent' => [10, 30] } }

    it 'enqueues job with "updated" action' do
      expect(service).to receive(:enqueue_ticket_worker).with(hash_including(time_sheet_action: :updated), 123, 789, 'Helpdesk::Ticket')
      service.call
    end
  end

  context 'when system trigger is true' do
    let(:model_changes) { { 'time_spent' => [0, 30] } }
    let(:system_trigger) { true }

    it 'uses system_user_id for doer_id' do
      allow(service).to receive(:system_user_id).and_return(999)
      expect(service).to receive(:enqueue_ticket_worker).with(hash_including(time_sheet_action: :added), 123, 999, 'Helpdesk::Ticket')
      service.call
    end
  end

  describe '#account_id' do
    let(:event) { 'dummy_event' }
    let(:payload) { {} }
    let(:service) { described_class.new(event: event, payload: payload) }
    let(:account_double) { double('Account', id: 42) }

    before do
      allow(Account).to receive(:current).and_return(account_double)
    end

    it 'returns the @account_id value' do
      expect(service.send(:account_id)).to eq(42)
    end
  end

  describe '#transaction_include_any_action?' do
   let(:consumer) { described_class.new(event: event, payload: {}) }
   subject { consumer.send(:transaction_include_any_action?, actions) }

   context 'when event includes create' do
   let(:event) { 'time_entry.create' }

   context 'when actions include :create' do
     let(:actions) { [:create, :destroy] }
     it { is_expected.to eq(true) }
   end

   context 'when actions do not include :create' do
     let(:actions) { [:destroy, :update] }
     it { is_expected.to eq(false) }
   end
 end

   context 'when actions include an unhandled action' do
     let(:event) { 'time_entry.create' }

     it 'returns false since no matching case branch is hit' do
       expect(service.send(:transaction_include_any_action?, [:some_other_action])).to eq(false)
     end
   end

   context 'when event includes destroy' do
     let(:event) { 'time_entry.destroy' }

     context 'when actions include :destroy' do
       let(:actions) { [:destroy, :update] }
       it { is_expected.to eq(true) }
     end

     context 'when actions do not include :destroy' do
       let(:actions) { [:create, :update] }
       it { is_expected.to eq(false) }
     end
   end

   context 'when event includes update' do
     let(:event) { 'time_entry.update' }

     context 'when actions include :update' do
       let(:actions) { [:update, :create] }
       it { is_expected.to eq(true) }
     end

     context 'when actions do not include :update' do
       let(:actions) { [:create, :destroy] }
       it { is_expected.to eq(false) }
     end
   end

   context 'when event does not include any matching string' do
     let(:event) { 'other.event' }
     let(:actions) { [:create, :destroy, :update] }

     it { is_expected.to eq(false) }
   end
 end

  context 'when user_present?(WORKFLOW) is false' do
   before do
     allow(service).to receive(:user_present?).with('workflow').and_return(false)
     allow(Account).to receive_message_chain(:current, :workflow_feature_enabled?).and_return(true)
   end

   it 'returns early without calling enqueue_ticket_worker' do
     expect(service).not_to receive(:enqueue_ticket_worker)
     service.call
   end
 end

  context 'when workflow_feature_enabled? is false' do
    before do
      allow(service).to receive(:user_present?).with('workflow').and_return(true)
      allow(Account).to receive_message_chain(:current, :workflow_feature_enabled?).and_return(false)
    end

    it 'returns early without calling enqueue_ticket_worker' do
      expect(service).not_to receive(:enqueue_ticket_worker)
      service.call
    end
  end
end
