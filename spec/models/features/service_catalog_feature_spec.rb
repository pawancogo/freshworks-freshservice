# frozen_string_literal: true
require 'spec_helper'

describe ServiceCatalogFeature do
  context 'when the account mode is ITSM' do
    describe '#catalog_items_to_draft_status' do
      before(:each) do
        Sidekiq::Worker.clear_all
      end

      context 'when service_catalog feature destroy for active customers' do
        before(:each) do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.service_catalog.create unless @account.features_included?(:service_catalog)
          @account.features.service_catalog.destroy
        end

        it 'should enqueue Catalog::ItemsBulkUpdateWorker' do
          Sidekiq::Testing.fake! do
            job = Catalog::ItemsBulkUpdateWorker.jobs[0]
            job['args'][0]&.delete('current_user_id')
            expect(job['args'][0]).to eq({ params: {catalog_item: {visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]}} }.deep_stringify_keys)
            expect(job['class']).to eq('Catalog::ItemsBulkUpdateWorker')
          end
        end
      end

      context 'when service_catalog feature destroy for trial customers' do
        before(:each) do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(false)
          @account.features.service_catalog.create unless @account.features_included?(:service_catalog)
          @account.features.service_catalog.destroy
        end

        it 'should not enqueue Catalog::ItemsBulkUpdateWorker for trial customers' do
          job = Sidekiq::Worker.jobs.select { |job| job['class'].eql?('Catalog::ItemsBulkUpdateWorker') }
          expect(job.size).to eq(0)
        end
      end
    end
  end

  context 'when the account mode is MSP', account_mode: :msp do
    before(:each) do
      Sidekiq::Worker.clear_all
      Account.current.features.service_catalog.destroy if Account.current.features_included?(:service_catalog)
    end

    describe '#seed_data' do
      context 'when account is a new signup' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:new_signup?).and_return(true)
          Account.current.features.service_catalog.create
        end

        it 'does not enqueue RequestedItemEsUpdate' do
          job = Sidekiq::Worker.jobs.select { |job| job['class'].eql?('RequestedItemEsUpdate') }
          expect(job.size).to eq(0)
        end
      end

      context 'when account is not a new signup' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:new_signup?).and_return(false)
          Account.current.features.service_catalog.create
        end

        it 'enqueues RequestedItemEsUpdate' do
          job = RequestedItemEsUpdate.jobs.last
          expect(job['class']).to eq('RequestedItemEsUpdate')
          job['args'][0]&.delete('current_user_id')
          expect(job['args'][0]).to eq({})
        end
      end
    end

    describe '#seed_reference_form' do
      context 'when account is a new signup' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:new_signup?).and_return(true)
          Account.current.features.service_catalog.create
        end

        it 'does not enqueue ServiceCatalogReferenceFormSeed' do
          job = Sidekiq::Worker.jobs.select { |job| job['class'].eql?('ServiceCatalogReferenceFormSeed') }
          expect(job.size).to eq(0)
        end
      end

      context 'when account is not a new signup' do
        before(:each) do
          allow_any_instance_of(Account).to receive(:new_signup?).and_return(false)
          Account.current.features.service_catalog.create
        end

        it 'enqueues ServiceCatalogReferenceFormSeed' do
          job = ServiceCatalogReferenceFormSeed.jobs.last
          expect(job['class']).to eq('ServiceCatalogReferenceFormSeed')
          job['args'][0]&.delete('current_user_id')
          expect(job['args'][0]).to eq({})
        end
      end
    end
  end
end
