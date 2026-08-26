class Admin::TeamHuddleController < Admin::AdminController
  include GlobalOnlyModuleValidationConcern
  
  before_action :access_check , only: [:index], unless: :allowed_plan?

  def index
    @team_huddle = current_account.collaboration_enabled?
  end

  def toggle
  	if params[:is_active].to_bool
  	  current_account.add_feature(:collaboration)
  	  flash[:notice] = I18n.t('collaboration.admin_page.enabled')
  	else
  	  current_account.remove_feature(:collaboration)
  	  flash[:notice] = I18n.t('collaboration.admin_page.disabled')
  	end	
  	head(:ok) do |page|
  	  show_ajax_flash page
  	end
  end
  
  private
  
  def allowed_plan?
    current_account.permissible_plan?(:collaboration) && !current_account.deprecated_team_huddle?
  end
  
  def access_check
    flash[:warning] = t('flash.general.access_denied')
    redirect_to(send(Helpdesk::ACCESS_DENIED_ROUTE)) and return
  end

end
