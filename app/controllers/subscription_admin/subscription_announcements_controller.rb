class SubscriptionAdmin::SubscriptionAnnouncementsController < ApplicationController
  include AdminControllerMethods
  include SubscriptionAnnouncementMethods

  before_action :build_object, only: :new

  def index
    @product = formated_announcements
  end

  def create
   if @errors.present?
    flash.now[:notice] = @errors.to_sentence
    load_edited_fields(build_object)
    render :new
   else
    @announcement = scoper.new(convert_time_to_utc)
    if @announcement.save
      redirect_to(admin_announcements_path, notice: "A new Announcement was successfully created.")
    else
      render action: "new"
    end
   end
  end

  def update
   if @errors.present?
    flash.now[:notice] = @errors.to_sentence
    load_edited_fields(load_object)
    render :edit
   else
    if @announcement.update(convert_time_to_utc)
      redirect_to(admin_announcements_path, notice: "Announcement was successfully updated.", action: "index")
    else
      render action: "index"
    end
   end
  end

  def destroy
    @announcement.destroy
    redirect_to(admin_announcements_path)
  end

  protected

  def check_admin_user_privilege
    check_user_previlege(:announcements)
  end
end
