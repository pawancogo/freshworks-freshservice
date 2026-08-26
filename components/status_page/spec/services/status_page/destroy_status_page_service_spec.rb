# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe StatusPage::DestroyStatusPageService, type: :serviceobject do
  include WorkspacesHelper
  before(:each) do
    @account.features.status_page.create
  end

  describe '#call' do

    context 'with ESM feature' do
      before(:each) do
        primary_workspace.make_current
      end

      let(:primary_workspace) { Workspace.primary_workspace }
      let(:status_pages) { save_status_page_config(count: 3)&.config[:status_pages] }
      let(:config) { Config.status_page(primary_workspace) }

      context 'for invalid case' do
        context 'when config is nil & status_page_config is nil' do
          it 'does nothing' do
            expect { described_class.call(config: nil, status_page: nil) }.not_to change(status_pages, :count)
          end
        end
        context 'when status_page_config is nil' do
          it 'does nothing' do
            expect { described_class.call(config: config, status_page: nil) }.not_to change(status_pages, :count)
          end
        end
        context 'when config is nil' do
          it 'does nothing' do
            expect { described_class.call(config: nil, status_page: status_pages.first) }.not_to change(status_pages, :count)
          end
        end
      end

      context 'for valid case' do
        it 'deletes status page config and enqueues mappings cleanup workers with status_page_id' do
          to_be_deleted = status_pages.first
          allow_any_instance_of(Config).to receive(:update).and_return(false)
          expect(StatusPage::Ticket::CleanupWorker).to receive(:enqueue).with(status_page_id: to_be_deleted[:id])
          expect(StatusPage::Maintenance::CleanupWorker).to receive(:enqueue).with(status_page_id: to_be_deleted[:id])
          described_class.call(config: config, status_page: to_be_deleted)
          status_pages = Config.status_page_config(primary_workspace)[:status_pages]
          expect(status_pages.map { |status_page| status_page[:id] }).not_to include(to_be_deleted)
          expect(status_pages).not_to include(to_be_deleted)
        end
      end
    end
  end
end
