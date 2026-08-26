class SubscriptionAdmin::SubscriptionPlansController < ApplicationController
  include ModelControllerMethods
  include AdminControllerMethods
  before_action :set_selected_tab
  
  protected  
    def load_object
      @obj = @subscription_plan = SubscriptionPlan.find_by(name: params[:id])
    end    
    
    def set_selected_tab
        @selected_tab = :plans
     end

    def check_admin_user_privilege
       check_user_previlege(:plans)
    end 
end
