# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Workspaces::UnlinkAnnouncementsService, type: :service, account_mode: :msp do
  include WorkspaceTestHelper
  include Itil::AnnouncementHelper

  describe '#call' do
    let(:workspace) { create_workspace({}) }

    context 'when no workspace is provided' do
      it 'does not delete announcements mappings' do
        expect { described_class.call(workspace: nil) }.not_to change(Itil::ItemAccessMapping, :count)
      end
    end

    context 'when workspace is provided' do
      subject { described_class.call(workspace: workspace) }
      let(:new_workspace) { create_workspace({}) }

      context 'when no announcements are linked' do
        before do
          create_announcement_with_group_visibility(visible_to_workspace_ids: [new_workspace.display_id])
        end

        it 'does not delete announcements mappings' do
          expect { subject }.not_to change(Itil::ItemAccessMapping, :count)
        end
      end

      context 'when announcements are linked' do
        before do
          create_announcement_with_group_visibility(visible_to_workspace_ids: [workspace.display_id])
        end

        it 'deletes announcements mappings' do
          expect { subject }.to change(workspace.itil_item_access_mappings, :count).by(-1)
        end
      end

      context 'when announcements are linked in batches' do
        before do
          2.times do
            create_announcement_with_group_visibility(visible_to_workspace_ids: [workspace.display_id])
          end
          stub_const('ApiConstants::MAX_BULK_ITEMS', 1)
        end

        it 'deletes announcements mappings' do
          expect { subject }.to change(workspace.itil_item_access_mappings, :count).by(-2)
        end
      end

      context 'when announcements are linked to multiple workspaces' do
        before do
          create_announcement_with_group_visibility(visible_to_workspace_ids: [workspace.display_id, new_workspace.display_id])
        end

        it 'deletes announcements mappings' do
          expect { subject }.to change(workspace.itil_item_access_mappings, :count).by(-1)
        end

        it 'does not delete announcements mappings for other workspaces' do
          expect { subject }.not_to change(new_workspace.itil_item_access_mappings, :count)
        end
      end
    end
  end
end
