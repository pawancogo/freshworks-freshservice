class Integrations::BoxController < ApplicationController
	
  skip_before_action :check_privilege
  before_action :load_objects

  def choose
    @page_title = I18n.t('integrations.box.chooser_title')
    render :layout => false
  end

  private
  	def load_objects
  		@installed_app = current_account.installed_applications.with_name('box').first
  		@user_credential = @installed_app.user_credentials.find_by(user_id: current_user.id) if @installed_app and current_user
      @auth_status = params[:auth_status] || "success"
  	end
end
