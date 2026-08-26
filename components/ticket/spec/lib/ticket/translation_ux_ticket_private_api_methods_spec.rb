# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::TicketPrivateApiMethods, type: :unit do
  describe '#ticket_user_preferences' do
    let(:test_object) { Object.new.extend(described_class) }
    let(:ticket) { instance_double(Helpdesk::Ticket) }
    let(:account) { instance_double(Account, ai_copilot_translation_ux_improvements?: true) }
    let(:user) { instance_double(User, id: 42) }

    before do
      test_object.instance_variable_set(:@item, ticket)
      allow(Account).to receive(:current).and_return(account)
      allow(User).to receive(:current).and_return(user)
      allow(ticket).to receive(:reply_translation_disabled_user_ids).and_return(disabled_ids)
    end

    let(:disabled_ids) { [] }

    context 'when translation UX is off or there is no current user' do
      it 'returns reply_translation_toggle_disabled false when feature is off' do
        allow(account).to receive(:ai_copilot_translation_ux_improvements?).and_return(false)
        expect(test_object.send(:ticket_user_preferences)).to eq(reply_translation_toggle_disabled: false)
      end

      it 'returns reply_translation_toggle_disabled false when Account.current is nil' do
        allow(Account).to receive(:current).and_return(nil)
        expect(test_object.send(:ticket_user_preferences)).to eq(reply_translation_toggle_disabled: false)
      end

      it 'returns reply_translation_toggle_disabled false when User.current is nil' do
        allow(User).to receive(:current).and_return(nil)
        expect(test_object.send(:ticket_user_preferences)).to eq(reply_translation_toggle_disabled: false)
      end
    end

    context 'when feature is on and user is present' do
      it 'returns false when current user is not in disabled list' do
        allow(ticket).to receive(:reply_translation_disabled_user_ids).and_return([1, 2])
        expect(test_object.send(:ticket_user_preferences)).to eq(reply_translation_toggle_disabled: false)
      end

      it 'returns false when reply_translation_disabled_user_ids is nil (Array(nil) is empty)' do
        allow(ticket).to receive(:reply_translation_disabled_user_ids).and_return(nil)
        expect(test_object.send(:ticket_user_preferences)).to eq(reply_translation_toggle_disabled: false)
      end

      it 'returns true when current user id is in disabled list' do
        allow(ticket).to receive(:reply_translation_disabled_user_ids).and_return([1, 42, 99])
        expect(test_object.send(:ticket_user_preferences)).to eq(reply_translation_toggle_disabled: true)
      end

      it 'matches string ids in disabled list (map(&:to_i) on stored ids)' do
        allow(ticket).to receive(:reply_translation_disabled_user_ids).and_return(%w[42])
        expect(test_object.send(:ticket_user_preferences)).to eq(reply_translation_toggle_disabled: true)
      end

      it 'matches using User.current.id.to_i when id is a string' do
        allow(User).to receive(:current).and_return(instance_double(User, id: '42'))
        allow(ticket).to receive(:reply_translation_disabled_user_ids).and_return([42])
        expect(test_object.send(:ticket_user_preferences)).to eq(reply_translation_toggle_disabled: true)
      end
    end
  end
end
