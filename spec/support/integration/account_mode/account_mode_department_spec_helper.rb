# frozen_string_literal: true
module Integration
  module AccountMode
    module AccountModeDepartmentSpecHelper
      def build_itil_department_for_account_mode_spec!(name_suffix)
        name = "acct-mode-#{name_suffix}-#{SecureRandom.hex(4)}"; now = Time.current; workspace_id = Workspace.primary_workspace_display_id
        Itil::Department.insert_all([{ name: name, description: 'account mode spec', account_id: @account.id, workspace_id: workspace_id, created_at: now, updated_at: now }])
        Itil::Department.find_by!(account_id: @account.id, name: name, workspace_id: workspace_id)
      end
    end
  end
end
