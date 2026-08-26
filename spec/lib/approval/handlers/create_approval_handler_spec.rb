# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Approval::Handlers::CreateApprovalHandler do
  let(:parent_obj) { double('parent_obj', id: 1, class: double(name: 'Itil::Change'), owner: true, responder_id: 2, display_id: '123', workspace_id: 1, group_id: 1) }
  let(:params) { { approval_type: 'type', email_content: 'content', notified_to: %w[1 2] } }
  let(:options) { {} }
  let(:client) { double('client') }
  let(:response) { double('response', success?: true) }
  let(:member1) { double('Member', name: 'John Doe') }
  let(:member2) { double('Member', name: 'Jane Smith') }
  let(:members) { [member1, member2] }

  subject { described_class.new(params: params, parent_obj: parent_obj, options: options, client: client) }

  before do
    allow_any_instance_of(described_class).to receive(:members).and_return(members)
    allow(client).to receive(:create_approval).and_return(response)
    allow(Account.current).to receive_message_chain(:users, :where, :ids).and_return([1, 2])
    allow(Itil::Notifier).to receive(:send_with_sidekiq)
    allow(Itil::Delegation).to receive(:current_delegation).and_return(double(delegatee_id: 123))
    allow(User).to receive_message_chain(:current, :id).and_return(1)
    allow(members).to receive(:ids).and_return([1, 2])
    allow(members).to receive(:pluck).with(:name).and_return(members.map(&:name))
  end

  describe '#call' do
    context 'when parent_obj is of class Itil::Change and has an owner' do
      it 'calls the client to create approval' do
        expect(client).to receive(:create_approval)
        subject.call
      end

      it 'sends an email notification if the response is successful' do
        expect(Itil::Notifier).to receive(:send_with_sidekiq)
        subject.call
      end
    end

    context 'when the response is unsuccessful' do
      let(:response) { double('response', success?: false) }

      it 'does not send an email notification' do
        expect(Itil::Notifier).not_to receive(:send_with_sidekiq)
        subject.call
      end
    end
  end
end
