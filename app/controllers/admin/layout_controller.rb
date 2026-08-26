# frozen_string_literal: true
class Admin::LayoutController < Admin::AdminController
  include Admin::LayoutHelper
  verify_workspace_access! mod: :closure_rules, only: [:closure_rules]
  before_action :load_object, only: [:closure_rules]

  def audit_logs
    requires_feature(:audit_log)
    return if performed?
    render template: "/admin/audit_logs/index"
  end

  def closure_rules
    render template: "/admin/closure_rules/index"
  end
end
