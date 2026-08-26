class Admin::FormTemplatesController < Admin::AdminController
  verify_workspace_access! mod: :form_templates

	def index
	end
end
