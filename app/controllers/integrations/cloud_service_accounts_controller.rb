# frozen_string_literal: true
class Integrations::CloudServiceAccountsController < Admin::AdminController
  before_action :check_required_features
  skip_before_action :check_privilege, :verify_authenticity_token, :check_day_pass_usage_with_user_time_zone, :set_msg_id, :handle_existing_items, only: [:update_status], raise: false
  before_action :authenticate_service_token, only: :update_status # ServiceConfig/JWT based authentication
  before_action :init_form_hash, only: [:create, :update, :destroy]
  before_action :load_cloud_service_account, only: [:edit, :create, :update, :destroy, :update_status]
  before_action :set_status_code, only: :update

  def index
    @cloud_service_accounts = current_account.send(controller_name)

    if @cloud_service_accounts.blank?
      redirect_to action: 'new', first: 'true'
    else
      render template: 'integrations/saas_discovery/index', locals: {
        integration_name: app_name
      }
    end
  end

  def new
    @cloud_service_account = current_account.send(controller_name).new
    @cloud_service_account.type = app_name
    render 'integrations/saas_discovery/new'
  end

  def edit
    render 'integrations/saas_discovery/edit'
  end

  def create
    begin
      @cloud_service_account.save!
      flash[:notice] = t('integrations.saas_common.create.success')
      redirect_to action: :index
    rescue => e
      Rails.logger.error e.message
      flash.now[:notice] = t('integrations.saas_common.create.error')
      render 'integrations/saas_discovery/new'
    end
  end

  def update
    if @cloud_service_account.update(cloud_service_params)
      flash[:notice] = t('integrations.saas_common.update.success')
      redirect_to action: :index
    else
      flash[:notice] = t('integrations.saas_common.update.error')
      render 'integrations/saas_discovery/edit'
    end
  end

  def destroy
    @cloud_service_account.destroy!
    render json: { status: true }.to_json
  rescue
    render json: { status: false, errors: t('integrations.saas_common.delete.failure') }.to_json
  end

  # Dedicated status update endpoint for Orchestrator service
  def update_status
    begin
      @cloud_service_account.from_orchestrator = true
      @cloud_service_account.status = params[:status]
      @cloud_service_account.last_audit_time = Time.zone.now
      @cloud_service_account.save!
      render json: { status: true }
    rescue
      Rails.logger.info "Error while updating the app status. Account: #{current_account.id}; app_id: #{params[:id]}"
      render json: { status: false, error: 'Unable to update the app status' }, status: 400
    end
  end

  private

    def accessible_permit_keys
      # Based on the model attributes for Okta, GSuite, and Azure AD integrations
      [:org_url, :api_token, :private_key_identifier, :private_key, :client_email, :domain, :subject, :client_id, :secret_key, :active_directory_domain, :name, :service_type]
    end

    def cloud_service_params
      params.require(nscname).permit(*accessible_permit_keys)
    end

  def cname
    @cname ||= controller_name.singularize
  end

  def nscname
    @nscname ||= controller_path.gsub('/', '_').singularize
  end

  def app_name
    @app_name ||= cname.split('_')[0]
  end

  def init_form_hash
    @form_hash = params[nscname].present? ? cloud_service_params : {}
  end

  def load_cloud_service_account
    @cloud_service_account = current_account.send(controller_name).find(params[:id]) unless params[:id].nil?
    @cloud_service_account ||= current_account.send(controller_name).build(@form_hash)
    @cloud_service_account.cname = controller_name
    @cloud_service_account.type = app_name
  end

  def set_status_code
    @cloud_service_account.disabled = 0
    @cloud_service_account.status_code = nil
  end

  def check_required_features
    return if current_account.features_included?(FeatureConstants::CMDB) && current_account.features_any?(FeatureConstants::SAAS_MANAGEMENT)
    respond_to do |format|
      format.json { render json: { success: false, message: 'Required features missing!'} }
      format.html do
        @show_access_denied = true
        render template: 'integrations/saas_discovery/index', locals: {
          integration_name: app_name
        }
      end
    end
  end
end
