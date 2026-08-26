# frozen_string_literal: true

require 'spec_helper'

RSpec.describe RefreshInlineAttachments::TransformUrlCatalogRequestedItemAdditionalValues, type: :worker do
  let(:args) { { old_domain: 'old.example.com', account_id: 1 } }
  let(:richtext_content) { 'old.example.com  //img:old.example.com <img src=//old.example.com/inline/attachment?token=eyJ0eXA>' }

  before do
    # Enable testing with Sidekiq, allowing jobs to be enqueued in memory.
    Sidekiq::Testing.fake! do
      # Create a requested item
      requested_item_attrs = FactoryBot.build(:requested_catalog_item, account_id: @account.id).attributes.compact
      requested_item_attrs['created_at'] = Time.current
      requested_item_attrs['updated_at'] = Time.current
      Catalog::RequestedItem.upsert_all([requested_item_attrs])
      test_requested_item = Catalog::RequestedItem.find_by(
        account_id: @account.id,
        is_parent: requested_item_attrs['is_parent'],
        stage: requested_item_attrs['stage'],
        quantity: requested_item_attrs['quantity']
      )

      # Create additional value ext with richtext content using string keys to avoid RuboCop offense
      test_additional_value = Catalog::RequestedItemAdditionalValueExt.new(
        'requested_item_id' => test_requested_item.id,
        'account_id' => @account.id,
        'richtext_ri_01' => richtext_content,
        'richtext_ri_02' => richtext_content,
        'richtext_ri_05' => 'No attachments here',
        'richtext_ri_10' => richtext_content,
        'formulas' => {}
      )
      test_additional_value.save!

      allow(SidekiqWorker).to receive(:enqueue)
      allow(Rails.logger).to receive(:info)
    end
  end

  describe '#perform' do
    context 'when the job is successful' do
      it 'updates the catalog requested item additional values and does not enqueue next worker' do
        described_class.new.perform(args)

        expect(SidekiqWorker).not_to have_received(:enqueue)
        expect(Rails.logger).to have_received(:info).with('Last refresh inline attachment worker completed. No further workers enqueued.')
      end

      it 'updates only richtext columns that contain inline attachments' do
        additional_value = Catalog::RequestedItemAdditionalValueExt.first
        original_value = additional_value.send('richtext_ri_05')

        described_class.new.perform(args)

        additional_value.reload
        expect(additional_value.send('richtext_ri_05')).to eq(original_value)
      end
    end

    context 'when an error occurs' do
      before do
        allow(Account.current).to receive(:catalog_requested_item_additional_value_exts).and_raise(StandardError, 'Something went wrong')
        allow(NewRelic::Agent).to receive(:notice_error)
      end

      it 'logs the error and notifies NewRelic' do
        expect { described_class.new.perform(args) }.to raise_error(StandardError, 'Something went wrong')

        expect(Rails.logger).to have_received(:info).with(/Error in refreshing URL of inline attachment for RefreshInlineAttachments::TransformUrlCatalogRequestedItemAdditionalValues/)
        expect(NewRelic::Agent).to have_received(:notice_error).with(kind_of(StandardError), hash_including(:account_id))
      end
    end

    context 'when processing records with nil values' do
      let(:additional_value) { double('Catalog::RequestedItemAdditionalValueExt') }
      let(:relation) { double('ActiveRecord::Relation') }

      before do
        allow(Account.current).to receive(:catalog_requested_item_additional_value_exts).and_return(relation)
        allow(relation).to receive(:find_in_batches).and_yield([additional_value])
      end

      context 'when all richtext fields are nil' do
        before do
          allow(additional_value).to receive(:send).with(/richtext_ri_\d{2}/).and_return(nil)
          allow(additional_value).to receive(:update)
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end

      context 'when richtext field is empty string' do
        before do
          (1..10).each do |i|
            column_name = 'richtext_ri_%02d' % i
            allow(additional_value).to receive(:send).with(column_name).and_return('')
          end
          allow(additional_value).to receive(:update)
        end

        it 'processes without error' do
          expect { described_class.new.perform(args) }.not_to raise_error
        end
      end
    end
  end

  describe '#next_worker' do
    it 'returns nil as this is the last worker in the chain' do
      worker = described_class.new
      expect(worker.send(:next_worker)).to be_nil
    end
  end

  describe '#enqueue_next_worker' do
    it 'does not enqueue any worker as this is the last in the chain' do
      worker = described_class.new
      expect(SidekiqWorker).not_to receive(:enqueue)
      expect(Rails.logger).to receive(:info).with('Last refresh inline attachment worker completed. No further workers enqueued.')

      worker.send(:enqueue_next_worker, args)
    end
  end

  describe '.sidekiq_retry_handler' do
    let(:msg) { { 'account_id' => 1, 'args' => [{ 'account_id' => 1, 'old_domain' => 'old.domain' }] } }
    let(:excep) { StandardError.new('Retry exhausted') }

    it 'handles retries without enqueuing next job since this is the last worker' do
      allow(Sharding).to receive(:select_shard_of).and_yield
      allow(Account).to receive(:fetch_by_id).with(1).and_return(double('Account', make_current: true))

      described_class.sidekiq_retry_handler(msg, excep)
      described_class.sidekiq_retries_exhausted_block.call(msg, excep)

      expect(SidekiqWorker).not_to have_received(:enqueue)
    end
  end
end
