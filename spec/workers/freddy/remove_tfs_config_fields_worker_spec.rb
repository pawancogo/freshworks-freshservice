# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freddy::RemoveTfsConfigFieldsWorker, type: :worker do
  let(:account) { Account.fetch_by_id(1) }
  let(:worker) { described_class.new }

  describe '#perform' do
    after { Account.reset_current_account }

    it 'returns without calling the service when Account.current is absent' do
      Account.reset_current_account
      expect(Freddy::RemoveTfsConfigFieldsService).not_to receive(:new)

      worker.perform(account_id: account.id)
    end

    it 'delegates to RemoveTfsConfigFieldsService with the current subscription' do
      account.make_current
      service = instance_double(Freddy::RemoveTfsConfigFieldsService)
      expect(Freddy::RemoveTfsConfigFieldsService).to receive(:new).with(account.subscription).and_return(service)
      expect(service).to receive(:call)

      worker.perform(account_id: account.id)
    end
  end
end
