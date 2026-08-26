class Integrations::CtiAdminController < Admin::AdminController
  include Integrations::Marketplace::LayoutHelper

  before_action :load_app
  before_action :create_app
  before_action :check_iframe_size, :check_iframe_url, only: [:install_or_update]
  APP_NAME = Integrations::Constants::APP_NAMES[:cti]

  def edit
    render :template => "integrations/applications/cti_admin_settings", :locals => {
             :application_name => @application.name,
             :used_cti_phones => [],
             :unused_cti_phones => []
           }
  end


  def install_or_update
    @installed_app.set_configs params[:configs]
    if params[:configs][:cti_ctd_user_name].blank?
      @installed_app.configs[:inputs][:password] = ""
    end
    @installed_app.save!
    flash[:notice] = t(:'flash.application.update.success')
    redirect_to integrations_applications_path
  end

  private

  def load_app
    @application = Integrations::Application.find_by(name: APP_NAME)
    @installed_app = current_account.installed_app_data(:cti) || current_account.installed_applications.build(:application => @application, :configs => {:inputs => {"softfone_enabled" => "0"}})
  end

  def check_iframe_size
    if(params[:configs][:softfone_enabled].to_bool)
      params[:configs][:cti_iframe_height] = params[:configs][:cti_iframe_height].to_i.to_s
      params[:configs][:cti_iframe_width] = params[:configs][:cti_iframe_width].to_i.to_s
    end
  end

  def check_iframe_url
    if(params[:configs][:softfone_enabled].to_bool)
      begin
        url_params = params[:configs][:cti_iframe_url].dup
        while url_params.gsub!(/\{[^{}]*\}/,""); end
        url = URI.parse(url_params)
        raise "invalid iframe url" unless url.kind_of?(URI::HTTP) || url.kind_of?(URI::HTTPS)
      rescue Exception => e
        Rails.logger.error "invalid url \n#{e.message}\n#{e.backtrace.join("\n\t")}"
        flash[:error] = t(:'flash.application.update.error')
        redirect_to integrations_applications_path
      end
    end
  end

  def create_app
    unless @installed_app
      @installed_app = current_account.installed_applications.build(:application => @application)
      @installed_app.set_configs("softfone_enabled" => "1", "click_to_dial" => "1")
    end
  end
end
