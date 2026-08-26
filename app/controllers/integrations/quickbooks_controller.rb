class Integrations::QuickbooksController < ApplicationController

	include Integrations::OauthHelper
	include Integrations::Marketplace::LayoutHelper

	skip_before_action :check_session

	def render_success
		@installed_app = current_account.installed_applications.with_name(Integrations::Constants::APP_NAMES[:quickbooks]).first
		flash[:notice] = t(:'flash.application.install.success')
		render :template => "/integrations/applications/quickbooks_install_success", :layout => "remote_configurations"
	end
end
