# frozen_string_literal: true
require 'spec_helper'
require Rails.root.join("spec/support/workspaces_helper.rb")
module Itil
  RSpec.describe ApiApprovalsController, type: :controller, v2_controller: true do
    include JsonPattern
    include WorkspacesHelper
    before { setup }
    def wrap_cname(params)
      { api_approval: params }
    end

    def create_approval_template(options = {})
      params = { notification_type: (Itil::EmailNotification::SERVICE_REQUEST_APPROVAL), requester_notification: false, agent_notification: true, agent_template: "<p>Hi {{approval.member.name}}, <br /><br />A new {{ticket.ticket_type | downcase}}  has been submitted for your approval.<br /><br />\n                        <b>Request Summary</b><br /><br /><b>{{ticket.subject}} (\#{{ticket.id}})</b><br /><br /><b>Requester:</b> {{ticket.requester.name}}<br /><b>Priority:</b> {{ticket.priority}}\n                        <br /><b>Status:</b> {{ticket.status}}<br /><br />For Approval Link <a href=\"{{approval.portal_url}}\">  <b>click here</b></a>\n                        <br />", agent_subject_template: "Request for Approval - [\#{{ticket.id}}] {{ticket.subject}}", version: 2 }
      params[:workspace_id] = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      @account.email_notifications.create(params)
    end
    it "approval template" do
      begin
        (stub_private_api
        approval_template = create_approval_template
        get(:approval_template, controller_params)
        assert_response(200)
        expect(@account.email_notifications.find_by(notification_type: (Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)).agent_template.to_s).to(eq(JSON.parse(response.body))))
      ensure
        (approval_template&.destroy
        stub_public_api)
      end
    end
    it "approval template with workspace" do
      begin
        (stub_private_api

        approval_template = create_approval_template(workspace_id: primary_workspace.display_id)
        add_agent_to_workspace(@agent, privilege_list: (["edit_ticket_properties"]))
        get(:approval_template, controller_params(workspace_id: primary_workspace.display_id))
        assert_response(200)
        expect(primary_workspace.email_notifications.find_by(notification_type: (Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)).agent_template.to_s).to(eq(JSON.parse(response.body))))
      ensure
        (approval_template&.destroy

        stub_public_api)
      end
    end
    it "approval template with invalid workspace id" do
      begin
        (stub_private_api

        get(:approval_template, controller_params(workspace_id: Faker::Number.number(digits: 21)))
        assert_response(403))
      ensure
        (
        stub_public_api)
      end
    end
    it "approval template with invalid workspace id type" do
      begin
        (stub_private_api

        get(:approval_template, controller_params(workspace_id: Faker::Lorem.word))
        assert_response(403))
      ensure
        (stub_public_api
        )
      end
    end
    it "approval template without workspace id" do
      begin
        (stub_private_api

        approval_template = create_approval_template(workspace_id: primary_workspace.display_id)
        get(:approval_template, controller_params)
        assert_response(200)
        expect(primary_workspace.email_notifications.find_by(notification_type: (Itil::EmailNotification::SERVICE_REQUEST_APPROVAL)).agent_template.to_s).to(eq(JSON.parse(response.body))))
      ensure
        (approval_template&.destroy
        stub_public_api
        )
      end
    end
    it "approval template in workspace user do not have permission" do
      begin
        (stub_private_api

        new_workspace = create_workspace
        get(:approval_template, controller_params(workspace_id: new_workspace.display_id))
        assert_response(403))
      ensure
        (stub_public_api

        new_workspace&.destroy)
      end
    end
  end
end
