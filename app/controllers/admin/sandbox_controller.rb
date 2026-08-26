class Admin::SandboxController < Admin::AdminController
	include Sandbox::Helper::DestroyHelper
	before_action :authorized?
	before_action :org_account_info, only: [:index]
	before_action :render_404, if: -> { access_sb? }
    
	def authorized?
		access_denied unless current_account.show_sandbox?
	end

	def org_account_info
		sandbox_domain = current_account.full_domain.gsub(current_account.domain, "#{current_account.domain}-fs-sandbox")
		@org_acc_mapping_present = Freshid::V2::Models::Organisation.find_account_by_domain(sandbox_domain)
		@any_other_sandbox_present = any_other_active_sandbox_available?(current_account, current_account.sandbox_account_id)
	end

	def diff
		access_denied and return if current_account.is_prod?
		redirect_to resource_locator('admin_sandbox_index', :index) and return if !current_account.ws_prod?
	end

	def access_sb?
		!Account.current.esm_sandbox? || Account.current.can_show_im?
	end
end
