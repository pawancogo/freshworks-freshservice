class Integrations::IntegratedResourcesController < ApplicationController

  before_action :add_account_id, except: [:create]
  before_action :permit_params, only: [:create]

  def add_account_id
    params[:integrated_resource][:account] = current_account
  end

  def create
    Rails.logger.debug "Creating new integrated resource "+params.inspect
    begin
      newIntegratedResource = Integrations::IntegratedResource.createResource(params)
      if newIntegratedResource.blank?
        render :json => {:status=>:error}
      else
        render :json => newIntegratedResource
      end
    rescue Exception => msg
      puts "Something went wrong while creating an integrated resource ( #{msg})"
      render :json => {:status=>:error}
    end
  end

  def fetch_remote_integration_id
    Rails.logger.debug 'Finding integrated resource ' + params.inspect
    begin
      integrated_resource = Integrations::IntegratedResource.get_resource(params)
      render json: integrated_resource.blank? ? {status: :error} : integrated_resource
    rescue Exception => msg
      Rails.logger.error "Something went wrong while finding an integrated resource ( #{msg})"
      render json: {status: :error}
    end
  end

=begin #Not using this part of code anywhere
  def update #possible dead code
    Rails.logger.debug "Editing integrated resource "+params.inspect
    begin
      newIntegratedResource = Integrations::IntegratedResource.updateResource(params)
      if newIntegratedResource.blank?
        render :json => {:status=>:error}
      else
        render :json => newIntegratedResource
      end
    rescue Exception => msg
      puts "Something went wrong while updating an integrated resource ( #{msg})"
      render :json => {:status=>:error}
    end
  end
=end

  def delete
    Rails.logger.debug "Deleting integrated resource "+params.inspect
    begin
      status = Integrations::IntegratedResource.deleteResource(params)
      if status
        render :json => {:status=>status}
      else
        render :json => {:status=>:error}
      end
    rescue Exception => msg
      puts "Something went wrong while deleting an integrated resource ( #{msg})"
      render :json => {:status=>:error}
    end
  end

  private

  def permit_cname
    'integrated_resource'
  end

  def accessible_permit_keys
    Integrations::Constants::INTEGRATED_RESOURCE_PERMITTED_PARAMS
  end

  def permit_params
    params[permit_cname] = params[permit_cname].permit(*accessible_permit_keys)
  end
end
