class Admin::Integrations::FreshplugsController < Admin::AdminController

  before_action :can_enable_plug?, only: :enable
  before_action :load_application, only: [:edit, :update, :destroy, :enable, :disable]
  before_action :app_details, only: :destroy
  before_action :can_create_plug?, only: [:new, :create]

  def new
    redirect_to integrations_applications_path
  end

  def create
    unless params[:application].blank?
      widget_script = params[:application].delete(:script)
      view_pages = params[:application].delete(:view_pages)
      application = Integrations::Application.create_and_install(permit_application_params, widget_script, view_pages, current_account)#Permit application params to fix "cant mass assign attributes"
      flash[:notice] = t(:'flash.application.install.success')   
    end
    redirect_to edit_admin_integrations_freshplug_path(application.id)
  end

  def update
    unless params[:application].blank?
      widget_script = params[:application].delete(:script)
      view_pages = params[:application].delete(:view_pages)
      @application.update(permit_application_params)
      wid = @application.custom_widget
      wid.script = widget_script
      wid.display_in_pages_option = view_pages
      wid.save!
      flash[:notice] = t(:'flash.application.update.success')
    end
    redirect_to edit_admin_integrations_freshplug_path(@application.id)
  end

  def destroy
    if @application.destroy
      render :json => @app_details, :status => 200
    else
      head :internal_server_error
    end
  end

  def enable
    installed_app = @application.installed_applications.build(
                    :account_id => current_account.id,
                    :configs => {})
    if installed_app.save
      head :ok
    else
      head :internal_server_error
    end
  end

  def disable
    if @application.installed_applications.first.destroy
      head :ok
    else
      head :internal_server_error
    end
  end

  def custom_widget_preview
    render :partial => "/integrations/widgets/custom_widget_preview", :locals => {:params=>params}
  end

  private

  def can_create_plug?
    redirect_to integrations_applications_path unless current_account.new_freshplug?
  end

  def can_enable_plug?
    head :unauthorized unless current_account.new_freshplug?
  end
  
  def load_application
    @application = Integrations::Application.freshplugs(current_account).find(params[:id])
  end

  def app_details
    @app_details ||=
      {
        :name => @application.display_name,
        :application_id => @application.id,
        :classic_plug => true
      }
  end
  
  def permit_application_params
    params[:application].permit(:display_name, :description)
  end

end
