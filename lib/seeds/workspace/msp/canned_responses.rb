# frozen_string_literal: true
module Seeds
  module Workspace
    module Msp
      class CannedResponses < Seeds::BaseFixture
        def seed
          seed_canned_response_folders
        end

        private

        def seed_canned_response_folders

          Admin::CannedResponses::Folder.seed_many(
            :account_id, :name, :workspace_id,
            [
              {
                name: "General",
                is_default: true,
                folder_type: Admin::CannedResponses::Folder::FOLDER_TYPE_KEYS_BY_TOKEN[:default],
                account_id: current_account.id,
                workspace_id: current_workspace.display_id
              },
              {
                name: "Personal_#{current_account.id}",
                is_default: true,
                folder_type: Admin::CannedResponses::Folder::FOLDER_TYPE_KEYS_BY_TOKEN[:personal],
                account_id: current_account.id,
                workspace_id: current_workspace.display_id
              }
            ]
          )
        end
      end
    end
  end
end
