# frozen_string_literal: true

module Workspaces
  class WorkspaceApprovalService < ApplicationService
    attr_reader :workspace, :result

    def initialize(workspace:)
      @workspace = workspace
      @result = { success: false, data: {} }
    end

    def self.initiate_approval(workspace:)
      new(workspace: workspace).initiate_approval
    end

    def self.send_reminder(workspace:)
      new(workspace: workspace).send_reminder
    end

    def self.cancel_approval(workspace:)
      new(workspace: workspace).cancel_approval
    end

    def initiate_approval
      approvals_hash = [{
        actionable_method: ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[:delete_restricted_workspace],
        approval_status: ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested]
      }]

      workspace.approval_module_mappings_attributes = approvals_hash

      if workspace.save
        @result = { success: true, data: { approval_created: true } }
      else
        @result = { success: false, data: { errors: workspace.errors } }
      end

      @result
    end

    def send_reminder
      approval_mappings = workspace.approval_module_mappings.requested
      approval_mappings.each(&:resend_approval)

      @result = { success: true, data: { reminder_sent: true } }
      @result
    end

    def cancel_approval
      approval_mappings = workspace.approval_module_mappings.requested
      approval_mappings.each(&:cancel)

      workspace.approval_module_mappings_attributes = []

      if workspace.save
        @result = { success: true, data: { approval_cancelled: true } }
      else
        @result = { success: false, data: { errors: workspace.errors } }
      end

      @result
    end
  end
end
