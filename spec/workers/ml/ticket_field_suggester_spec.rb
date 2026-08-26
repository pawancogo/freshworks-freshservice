# frozen_string_literal: true
require 'rails_helper'
RSpec.describe Ml::TicketFieldSuggester::Feedback, type: :worker do
    let(:args) { { priority: 'High' } }

    context 'when mee_tfs_v2_erm? is true' do
      before { allow(Account.current).to receive(:mee_tfs_v2_erm?).and_return(true) }

      it 'calls perform_feedback_api_v2 on Helpdesk::MlTicketFieldSuggester with args' do
        suggester = instance_double(Helpdesk::MlTicketFieldSuggester)
        expect(Helpdesk::MlTicketFieldSuggester).to receive(:new).with(args).and_return(suggester)
        expect(suggester).to receive(:perform_feedback_api_v2)

        described_class.new.perform(args)
      end
    end

    context 'when mee_tfs_v2_erm? is false' do
      before { allow(Account.current).to receive(:mee_tfs_v2_erm?).and_return(false) }

      it 'calls perform_feedback_api on Helpdesk::MlTicketFieldSuggester with args' do
        suggester = instance_double(Helpdesk::MlTicketFieldSuggester)
        expect(Helpdesk::MlTicketFieldSuggester).to receive(:new).with(args).and_return(suggester)
        expect(suggester).to receive(:perform_feedback_api)

        described_class.new.perform(args)
      end
    end
  end
