class Helpdesk::CloudFilesController < ApplicationController  

  include HelpdeskControllerMethods
  
  skip_before_action :check_privilege
  before_action :check_destroy_permission, only: [:destroy]

  protected

    def scoper
      current_account.cloud_files
    end 

  def accessible_permit_keys
    [:url, :file_name, :application_id]
  end

  def allowed_permit_action?
    action.eql?(:create)
  end
end