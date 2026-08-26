module Itil::AnalyticReports 
  class ClearAccountData
  
    include Itil::AnalyticReports::AuthHelper
    
    def initialize(args)
      @account = args[:acc_id]  
      @analytics_enabled = args[:analytics_enabled]   
      @model_action = args[:action] || "update"
      @account_mode = args[:account_mode]
    end 
    
    def start
      update_analytics if @analytics_enabled
      update_reports_service
    end
    
    private
    
    def update_analytics #Freshreports (a.k.a freshvisuals)
      begin 
        auth_token = JWT.encode({}, WorkspaceStrategies::Helpers::Analytics.fetch('client_secret', account_mode: @account_mode), 'HS256')
        account_deletion_url = ACCOUNT_DELETION_URL % {:account => @account}
        resp = HTTParty.delete(account_deletion_url, {
          headers: { 'Content-Type' => 'application/json',
                      'auth' => auth_token,
                      'appName' => WorkspaceStrategies::Helpers::Analytics.fetch('client_name', account_mode: @account_mode)},
          timeout: 60,
        }) 
        if resp.success?
          Rails.logger.info "[FV-ACCOUNT-DEL] Account deleted successfully.."
        else 
          Rails.logger.info "[FV-ACCOUNT-DEL] Account deletion was not successfull with #{resp.inspect}"
        end
      rescue => e 
        Rails.logger.info "[FV-ACCOUNT-DEL] Account deletion request failed due to #{e.message} with #{e.backtrace}"
      end  
    end
    
    def update_reports_service
      message = {
          :model => "account",
          :object => "account",
          :action => @model_action,
          :account_id => @account,
          :action_epoch => Time.zone.now.to_f,
          :subscriber_properties => {},
      }
      message.merge!(club_analytics_message) if @analytics_enabled
      sqs_push(message)
    end 

    def club_analytics_message
      {
        :factory_report_properties => {
                :account_id      =>  @account,
                :module_name     =>  "account",  
                :item_object_id  =>  @account,
                :publish_action  => "destroy",
                :model_changes   => {},
                :action_epoch    =>  Time.zone.now.to_f
        }
      }
    end
    
    def sqs_push(msg)
      begin
        # account = Account.current || Account.fetch_by_id(@account)
        # return if account.stop_reports_data_publish?
        # $sqs_reports_etl.send_message(message_body: msg)
      rescue => e 
        Rails.logger.info "[FV-ACCOUNT-DEL] SQS message push failed due to #{e.message} with #{e.backtrace}"
      end
    end
  end
end