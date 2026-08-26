# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::Folder::UnmapPortal, type: :model do
  include SolutionsHelper

  before do
    @account.make_current
    allow(BaseRedis).to receive(:key_exists?).and_call_original
    allow_any_instance_of(Portal).to receive(:create_cert).and_return(true)
    allow(Fcm::ApiWrapper).to receive(:enqueue_status_poller).and_return(true)
  end

  describe '#call' do
    context 'when the account has exactly one portal' do
      before do
        portal_ids = @account.portals.ids
        expect(portal_ids.size).to eq(1), 'This example requires exactly one portal on the account; adjust fixtures or split accounts.'
      end

      it 'sets root folders from specific portal access mode to all (ignores folder_ids)' do
        category = create_category(is_default: false)
        root_specific = create_folder(
          name: "unmap-root-specific-#{SecureRandom.hex(4)}",
          description: 'r',
          visibility: 1,
          category_id: category.id
        )
        root_specific.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:specific])

        root_all = create_folder(
          name: "unmap-root-all-#{SecureRandom.hex(4)}",
          description: 'r2',
          visibility: 1,
          category_id: category.id
        )
        root_all.update_columns(portal_access_mode: Solution::Folder.portal_access_modes[:all])

        described_class.new(params: { folder_ids: [root_specific.id, 999_999] }).call

        expect(root_specific.reload.portal_access_mode).to eq('all')
        expect(root_all.reload.portal_access_mode).to eq('all')
      end
    end

    context 'when the account has more than one portal' do
      let!(:extra_portal) do
        @account.portals.create!(
          name: "extra-#{SecureRandom.hex(4)}",
          portal_url: "#{Faker::Internet.domain_word}-unmap.example.com",
          main_portal: false,
          preferences: {}
        )
      end

      it 'returns early when folder_ids is nil without enqueuing folder-article index jobs' do
        allow(SidekiqWorker).to receive(:enqueue)

        described_class.new(params: { folder_ids: nil }).call

        expect(SidekiqWorker).not_to have_received(:enqueue).with(Search::Update::FolderArticles, anything)
      end

      it 'returns early when folder_ids is blank' do
        allow(SidekiqWorker).to receive(:enqueue)

        described_class.new(params: { folder_ids: [] }).call

        expect(SidekiqWorker).not_to have_received(:enqueue).with(Search::Update::FolderArticles, anything)
      end

      it 'calls update_search_index_self_and_descendents on each requested folder' do
        category = create_category(is_default: false)
        folder = create_folder(
          name: "reindex-#{SecureRandom.hex(4)}",
          description: 'f',
          visibility: 1,
          category_id: category.id
        )

        allow(SidekiqWorker).to receive(:enqueue).and_call_original

        described_class.new(params: { folder_ids: [folder.id] }).call

        expect(SidekiqWorker).to have_received(:enqueue).with(
          Search::Update::FolderArticles,
          hash_including(:current_account_id, folder_id: folder.id)
        ).at_least(:once)
      end

      it 'does not enqueue for folder ids that do not exist in the account' do
        bogus_id = Solution::Folder.maximum(:id).to_i + 10_000

        allow(SidekiqWorker).to receive(:enqueue)

        described_class.new(params: { folder_ids: [bogus_id] }).call

        expect(SidekiqWorker).not_to have_received(:enqueue).with(Search::Update::FolderArticles, anything)
      end

      it 'does not reindex when folder_ids are only string keys (params uses :folder_ids)' do
        category = create_category(is_default: false)
        folder = create_folder(
          name: "reindex-string-keys-#{SecureRandom.hex(4)}",
          description: 'f',
          visibility: 1,
          category_id: category.id
        )

        allow(SidekiqWorker).to receive(:enqueue)

        described_class.new(params: { 'folder_ids' => [folder.id] }).call

        expect(SidekiqWorker).not_to have_received(:enqueue).with(Search::Update::FolderArticles, anything)
      end

      it 'raises NoMethodError when params is nil' do
        expect { described_class.new(params: nil).call }.to raise_error(NoMethodError)
      end
    end

    context 'when portals.count is zero (not the single-portal branch)' do
      before do
        allow(@account.portals).to receive(:count).and_return(0)
      end

      it 'takes the reindex path and returns when folder_ids is blank' do
        allow(SidekiqWorker).to receive(:enqueue)

        described_class.new(params: {}).call

        expect(SidekiqWorker).not_to have_received(:enqueue).with(Search::Update::FolderArticles, anything)
      end
    end
  end
end
