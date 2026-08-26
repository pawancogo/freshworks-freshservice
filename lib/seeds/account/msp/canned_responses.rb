# frozen_string_literal: true
module Seeds
  module Account
    module Msp
      class CannedResponses < Seeds::BaseFixture
        def seed
          seed_canned_response_folders
          seed_canned_responses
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
                workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              },
              {
                name: "Personal_#{current_account.id}",
                is_default: true,
                folder_type: Admin::CannedResponses::Folder::FOLDER_TYPE_KEYS_BY_TOKEN[:personal],
                account_id: current_account.id,
                workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              }
            ]
          )
        end

        def get_folder_id(folder_type)
          Admin::CannedResponses::Folder.find_by(workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, name: folder_type).id
        end

        def seed_canned_responses
          Admin::CannedResponses::Response.seed_many(
            :account_id, :workspace_id, :title,
            [
              {
                title: "We've received your request",
                content_html: "<div>Hi {{ticket.requester.name}}<br><br>Thank you for reaching out to us. Our team will look into this request and get back to you shortly. You can check the status of your request and add comments here: {{ticket.url_contact_view}}<br><br>Regards,<br>{{ticket.client.name}} Support Team</div>",
                helpdesk_accessible_attributes: {user_ids: [], group_ids: [], access_type: "0"},
                folder_id: get_folder_id('General'),
                account_id: current_account.id,
                workspace_id: ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
              }
            ]
          )
        end
      end
    end
  end
end
