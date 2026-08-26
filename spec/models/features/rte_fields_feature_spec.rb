# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RteFieldsFeature, type: :model do
  let(:account) { @account.make_current }

  before do
    allow(SidekiqWorker).to receive(:enqueue).and_call_original
  end

  describe '#process_downgrade' do
    let(:feature) { RteFieldsFeature.new(account: account) }

    it 'enqueues RteDowngradeWorker' do
      expect(SidekiqWorker).to receive(:enqueue).with(Catalog::RteDowngradeWorker, {})
      feature.send(:process_downgrade)
    end
  end
end
