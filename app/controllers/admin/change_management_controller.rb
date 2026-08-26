class Admin::ChangeManagementController < Admin::AdminController

  before_action :check_privilege
  before_action :authorized?

	private

    def authorized?
      access_denied unless Workspace.current.itil_enabled?
      access_denied if Workspace.current.global_workspace?
    end
end

