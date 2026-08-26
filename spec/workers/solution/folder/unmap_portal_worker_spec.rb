# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::Folder::UnmapPortalWorker, type: :worker do
  include SolutionsHelper

  before do
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
    @account.make_current
  end

  it { is_expected.to be_processed_in :solution_article_update }

  describe '#perform' do
    context 'with symbol-keyed args' do
      it 'runs UnmapPortal end-to-end for the single-portal branch' do
        portal_ids = @account.portals.ids
        skip 'Requires exactly one portal on the account' unless portal_ids.size == 1

        category = create_category(is_default: false)
        root = create_folder(
          name: "worker-root-#{SecureRandom.hex(4)}",
          description: 'w',
          visibility: 1,
          category_id: category.id
        )
        root.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])

        described_class.new.perform(folder_ids: [root.id])

        expect(root.reload.portal_access_mode).to eq('all')
      end
    end

    context 'with string keys (Sidekiq JSON)' do
      it 'still runs UnmapPortal without raising' do
        portal_ids = @account.portals.ids
        skip 'Requires exactly one portal on the account' unless portal_ids.size == 1

        expect do
          described_class.new.perform('folder_ids' => [])
        end.not_to raise_error
      end
    end

    context 'when args is nil' do
      it 'raises NoMethodError from UnmapPortal' do
        expect { described_class.new.perform(nil) }.to raise_error(NoMethodError)
      end
    end
  end
end
