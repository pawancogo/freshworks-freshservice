class Notification::ProductNotificationController < ApplicationController

  skip_before_action :determine_pod, :persist_user_agent, :set_time_zone, :check_session, :check_day_pass_usage
  
  def index
    @cache_content = notifications_content
    render :layout => false
  end

  private
    def notifications_content
      key = MemcacheKeys.key(:product_notification, current_user.language)
      MemcacheKeys.fetch(key) do
        @object = SubscriptionAnnouncement.latest_product_notifications
        render_to_string :partial => 'notification/product_notification'
      end
    end 
end
