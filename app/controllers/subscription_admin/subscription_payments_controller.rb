class SubscriptionAdmin::SubscriptionPaymentsController < ApplicationController
  skip_before_action :check_account_state
  include ModelControllerMethods
  include AdminControllerMethods
  before_action :set_selected_tab
  
  def index
    @total_revenue = SubscriptionPayment.sum(:amount)
    @payments = search
    @payments = @payments.paginate( :page => params[:page], :per_page => 30)
    fetch_day_pass_payments 
    
  end
  
  protected

  def fetch_day_pass_payments
   @day_pass_payments = SubscriptionPayment.joins("INNER JOIN  day_pass_purchases on day_pass_purchases.payment_id = subscription_payments.id")
    .group("DATE_FORMAT(subscription_payments.created_at, '%M, %Y')").order('subscription_payments.created_at' => 'desc').sum(:amount)
  end
  
  def search
    if !params[:start_date].blank? and !params[:end_date].blank?
      @revenue = SubscriptionPayment.where(['created_at between ? and  ?', "#{params[:start_date]}","#{params[:end_date]}"]).sum(:amount)
      SubscriptionPayment.where(['created_at between ? and  ?', "#{params[:start_date]}","#{params[:end_date]}"])
    else
      @revenue = SubscriptionPayment.where(created_at: (Time.now.beginning_of_month .. Time.now.end_of_month)).sum(:amount)
      SubscriptionPayment.order('created_at desc')
    end
  end
  
  def set_selected_tab
     @selected_tab = :payments
  end

  def check_admin_user_privilege
      check_user_previlege(:payments)
  end 
  
end