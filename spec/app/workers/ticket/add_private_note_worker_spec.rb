# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Ticket::AddPrivateNoteWorker, type: :worker do
  let(:user) { double('User', id: 1) }
  let(:account) { double('Account', id: 1) }
  let(:ticket) { double('Ticket', id: 42, notes: double('Notes')) }
  let(:args) { { ticket_ids: [ticket.id], note: 'Test note', user_id: user.id } }

  before do
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:tickets).and_return(double(visible: double(where: [ticket])))
    allow(account).to receive(:all_users).and_return(double(find_by: user))
    allow(User).to receive(:reset_current_user)
    allow(user).to receive(:make_current)
    allow(TimeZone).to receive(:set_time_zone)
    allow(ticket.notes).to receive(:build).and_return(double(save_note: true))
    allow(ticket).to receive(:friendly_reply_email)
  end

  describe '#set_current_user' do
    it 'sets the current user and time zone if user_id is present and user found' do
      worker = described_class.new
      expect(User).to receive(:reset_current_user)
      expect(account.all_users).to receive(:find_by).with(id: user.id).and_return(user)
      expect(user).to receive(:make_current)
      expect(TimeZone).to receive(:set_time_zone)
      worker.send(:set_current_user, args)
    end

    it 'returns early if current_user_id is missing' do
      worker = described_class.new
      expect(User).not_to receive(:reset_current_user)
      worker.send(:set_current_user, args.except(:user_id))
    end

    it 'returns early if user is not found' do
      worker = described_class.new
      allow(account.all_users).to receive(:find_by).with(id: user.id).and_return(nil)
      expect(User).to receive(:reset_current_user)
      expect(user).not_to receive(:make_current)
      worker.send(:set_current_user, args)
    end
  end

  describe '#perform' do
    it 'returns early if ticket_ids or note is blank' do
      worker = described_class.new
      expect(Account.current.tickets.visible).not_to receive(:where)
      worker.perform({ ticket_ids: [], note: 'Test note', current_user_id: user.id })
      worker.perform({ ticket_ids: [ticket.id], note: '', current_user_id: user.id })
    end

    it 'calls set_current_user and adds private note for each ticket' do
      worker = described_class.new
      expect(worker).to receive(:set_current_user).with(args).and_call_original
      expect(worker).to receive(:add_private_note_for_ticket).with(ticket, 'Test note').and_call_original
      worker.perform(args)
    end
  end
end
