# frozen_string_literal: true

module StatusPage
  module Migrations
    module Sync
      class ImportService < BaseService
        def initialize(fst_account_id:, workspace_id:)
          super(fst_account_id: fst_account_id)
          @workspace_id = workspace_id
        end

        private

        attr_reader :workspace_id

        def pre_migrate_setup
          workspace = current_account.workspaces_from_cache_by_display_ids[workspace_id]
          raise StatusPage::Exceptions::ImportException.new('Workspace not found', self.class.name) unless workspace

          workspace.make_current
        end

        def migrate
          ConfigsImportService.call(fst_account_id: fst_account_id)
          TicketsImportService.call(fst_account_id: fst_account_id)
          MaintenanceImportService.call(fst_account_id: fst_account_id)
        end

        def ensure_migrate_cleanup; end
      end
    end
  end
end
