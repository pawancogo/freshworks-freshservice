class SubscriptionAdmin::AnalyticsController < ApplicationController
  include ModelControllerMethods
  include AdminControllerMethods

   before_action :set_selected_tab

   
  def index
   @inactive_accounts = {}
   accounts = Helpdesk::Note.joins("INNER join subscriptions on helpdesk_notes.account_id = subscriptions.account_id")
    .where("subscriptions.state = 'active' and helpdesk_notes.incoming = 0 ").group("helpdesk_notes.account_id")
    .having(ActiveRecord::Base.send(:sanitize_sql_array,["max(helpdesk_notes.created_at) < ?", parse_date])).maximum(:created_at)
   accounts.each { |account_id, date|  @inactive_accounts.store(Account.fetch_by_id(account_id), date.strftime("%d %b, %Y")) }
		   
  end

  protected

  def parse_date
    params[:start_date].nil? ? (Time.zone.now.ago 1.week).beginning_of_day.to_fs(:db) : 
        Time.zone.parse(params[:start_date]).beginning_of_day.to_fs(:db) 
  end

  def set_selected_tab
     @selected_tab = :analytics
  end

  def check_admin_user_privilege
    check_user_previlege(:analytics)
  end 
  
end