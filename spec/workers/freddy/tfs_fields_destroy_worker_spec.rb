# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::TfsFieldsDestroyWorker, type: :worker do
  let(:account) { Account.fetch_by_id(1) }
  let(:worker) { described_class.new }

  describe '#perform' do
    before { account.make_current }

    after { Account.reset_current_account }

    it 'delegates to TicketFieldSuggesterHelper#cleanup_ml_tfs_after_freddy_copilot_removed' do
      helper = instance_double(Freddy::Central::TicketFieldSuggesterHelper)
      allow(Freddy::Central::TicketFieldSuggesterHelper).to receive(:new).and_return(helper)
      allow(helper).to receive(:cleanup_ml_tfs_after_freddy_copilot_removed)

      worker.perform({})

      expect(helper).to have_received(:cleanup_ml_tfs_after_freddy_copilot_removed)
    end
  end
end
