# frozen_string_literal: true

class Fdadmin::SubscriptionAnnouncementsController < Fdadmin::DevopsMainController
  include AdminControllerMethods
  include SubscriptionAnnouncementMethods
  skip_before_action :check_admin_user_privilege
  before_action :verify_body_params_signature, only: [:create, :update]
  skip_before_action :verify_signature, only: [:create, :update]

  def index
    respond_to do |format|
      format.json do
        render json: {announcements: formated_announcements}
      end
    end
  end

  def create
    result = {}
    if @errors.present?
      result[:status] = 'error'
      result[:errors] = @errors.to_sentence
    else
      @announcement = scoper.new(convert_time_to_utc)
      if @announcement.save
        result[:status] = 'success'
      else
        result[:status] = 'error'
      end
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def update
    result = {}
    if @errors.present?
      result[:status] = 'error'
      result[:errors] = @errors.to_sentence
    else
      if @announcement.update(convert_time_to_utc)
        result[:status] = 'success'
      else
        result[:status] = 'error'
      end
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
   end

  def destroy
    result = {}
    if @announcement.destroy
      result[:status] = 'success'
    else
      result[:status] = 'error'
    end
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end

  def get_announcement_obj
    params[:id].present? ? load_object : build_object
    load_default_data
    result = {
      announcement_obj: @announcement,
      permissions: @permissions,
      plans: @plans,
      features: @features,
      states: @states,
      account_type: @account_type
    }
    respond_to do |format|
      format.json do
        render json: result
      end
    end
  end
end
