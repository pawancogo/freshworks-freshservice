# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe StatusPage::Migrations::PreValidationService, type: :serviceobject do
  include WorkspaceHelper

  let(:workspace_id) { Workspace.primary_workspace.display_id }

  describe '#call' do
    context 'when status page feature is enabled' do
      before do
        @account.features.status_page.create
        reset_account_cache
      end

      after do
        @account.features.status_page.destroy
        reset_account_cache
      end

      context 'when workspace_id is provided' do
        it 'validates workspace and sets it as current' do
          expect(Workspace.current).to eq(Workspace.primary_workspace)
          described_class.call(workspace_id: workspace_id)
        end

        it 'raises exception message when workspace is not found' do
          expect { described_class.call(workspace_id: Faker::Number.number(digits: 8).to_i) }.to raise_error(StatusPage::Exceptions::ImportException, "#{described_class.name} - Workspace not found")
        end

        it 'raises exception message when workspace does not support status page' do
          hr_workspace = create_workspaces(template_type: Workspace::TEMPLATE_TYPE[:hr])
          expect { described_class.call(workspace_id: hr_workspace.display_id) }.to raise_error(StatusPage::Exceptions::ImportException, "#{described_class.name} - Workspace does not support status page")
        end

        context 'when given workspace already has a status page' do
          before { save_single_status_page_config }

          context 'when resync is false' do
            it 'does not raise any exception (allows adding new status pages)' do
              expect { described_class.call(workspace_id: workspace_id) }.not_to raise_error
            end
          end

          context 'when resync is true' do
            it 'does not raise any exception' do
              expect { described_class.call(workspace_id: workspace_id, resync: true) }.not_to raise_error
            end
          end
        end
      end

      context 'when workspace_id is not provided' do
        context 'when workspace is primary workspace' do
          it 'does not raise any exception' do
            expect { described_class.call }.not_to raise_error
          end

          it 'validates workspace and sets it as current' do
            expect(Workspace.current).to eq(Workspace.primary_workspace)
            described_class.call
          end
        end
      end
    end

    context 'when status page feature is not enabled' do
      before do
        @account.features.status_page.destroy
        reset_account_cache
      end

      it 'raises exception message' do
        expect { described_class.call }.to raise_error(StatusPage::Exceptions::ImportException, "#{described_class.name} - Status page feature is not enabled")
      end
    end
  end

  def reset_account_cache
    @account.reset_feature_from_cache_variable
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:features_list, @account.id))
    @account.reload
  end
end
