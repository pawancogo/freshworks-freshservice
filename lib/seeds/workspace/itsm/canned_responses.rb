# frozen_string_literal: true
module Seeds
  module Workspace
    module Itsm
      class CannedResponses < Seeds::BaseFixture
        def seed
          template_type = Current.workspace_creation_seeding[:template_type]
          curr_user = User.current
          ::Account.current.technicians.except(:order).first.make_current

          Admin::CannedResponses::Folder.seed_many(:account_id, :name, :workspace_id, canned_response_folder)

          begin
            send("seed_#{template_type}_workspace_data_cr")
          ensure
            curr_user&.make_current
          end
        end

        private

        def workspace_id
          Current.workspace_creation_seeding[:workspace_id]
        end

        def canned_response_folder
          [
            { name: 'General',
              is_default: true,
              account_id: current_account.id,
              workspace_id: workspace_id,
              folder_type: Admin::CannedResponses::Folder::FOLDER_TYPE_KEYS_BY_TOKEN[:default]
            },
            { name: "Personal_#{current_account.id}",
              is_default: true,
              account_id: current_account.id,
              workspace_id: workspace_id,
              folder_type: Admin::CannedResponses::Folder::FOLDER_TYPE_KEYS_BY_TOKEN[:personal]
            }
          ]
        end

        def get_folder_id(folder_type)
          Admin::CannedResponses::Folder.find_by(workspace_id: workspace_id, name: folder_type).id
        end

        def seed_hr_workspace_data_cr
          Admin::CannedResponses::Response.seed_many(:account_id, :workspace_id, :title, [
            { title: "We've received your request",
              content_html: "<div> Hi {{ticket.requester.name}} </br></br> Thank you for reaching out to us. Our team will look into this request and get back to you shortly. You can check the status of your request and add comments here: {{ticket.portal_url}} </br></br> Regards, <br>HR Support Team </br>  </div>",
              helpdesk_accessible_attributes: {user_ids: [], group_ids: [], access_type: "0"},
              folder_id: get_folder_id('General'),
              account_id: current_account.id,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_it_workspace_data_cr
          Admin::CannedResponses::Response.seed_many(:account_id, :workspace_id, :title, [
            { title: "We've received your request",
              content_html: "<div>Hi {{ticket.requester.name}} <br><br>Thank you for reaching out to us. Our team will look into this request and get back to you shortly. You can check the status of your request and add comments here: {{ticket.portal_url}} <br><br>Regards, <br>{{workspace_name}} Support Team</div>",
              helpdesk_accessible_attributes: {user_ids: [], group_ids: [], access_type: "0"},
              folder_id: get_folder_id('General'),
              account_id: current_account.id,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_facilities_workspace_data_cr
          Admin::CannedResponses::Response.seed_many(:account_id, :workspace_id, :title, [
            { title: "We've received your request",
              content_html: "<div>Hi {{ticket.requester.name}} <br><br>Thank you for reaching out to us. Our team will look into this request and get back to you shortly. You can check the status of your request and add comments here: {{ticket.portal_url}} <br><br>Regards, <br>Workplace Services Support Team </div>",
              helpdesk_accessible_attributes: {user_ids: [], group_ids: [], access_type: "0"},
              folder_id: get_folder_id('General'),
              account_id: current_account.id,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_legal_workspace_data_cr
          Admin::CannedResponses::Response.seed_many(:account_id, :workspace_id, :title, [
            { title: "We've received your request",
              content_html: "<div>Hi {{ticket.requester.name}} <br><br>Thank you for reaching out to us. Our team will look into this request and get back to you shortly. You can check the status of your request and add comments here: {{ticket.portal_url}} <br><br>Regards, <br>Legal Support Team</div>",
              helpdesk_accessible_attributes: {user_ids: [], group_ids: [], access_type: "0"},
              folder_id: get_folder_id('General'),
              account_id: current_account.id,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_finance_workspace_data_cr
          Admin::CannedResponses::Response.seed_many(:account_id, :workspace_id, :title, [
            { title: "We've received your request",
              content_html: "<div>Hi {{ticket.requester.name}} <br><br>Thank you for reaching out to us. Our team will look into this request and get back to you shortly. You can check the status of your request and add comments here: {{ticket.portal_url}} <br><br>Regards, <br>Finance Support Team</div>",
              helpdesk_accessible_attributes: {user_ids: [], group_ids: [], access_type: "0"},
              folder_id: get_folder_id('General'),
              account_id: current_account.id,
              workspace_id: workspace_id
            }]
          )
        end

        def seed_all_purpose_workspace_data_cr
          seed_it_workspace_data_cr
        end

        def seed_blank_template_workspace_data_cr
        end
      end
    end
  end
end
