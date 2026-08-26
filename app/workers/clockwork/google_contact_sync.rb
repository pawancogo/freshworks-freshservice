class Clockwork::GoogleContactSync < BaseWorker

  sidekiq_options queue: :integrationbg_Worker

  def perform(args)  	
  	Sharding.run_on_all_replicas do
			google_account_ids = ActiveRecord::Base.connection.select_all("select google_accounts.id,google_accounts.account_id from google_accounts
				join installed_applications ON installed_applications.account_id=google_accounts.account_id and google_accounts.installed_application_id=installed_applications.id
				join subscriptions on subscriptions.account_id = installed_applications.account_id and subscriptions.state != 'suspended'
				join applications on applications.id = installed_applications.application_id
				where applications.name = '#{Integrations::Constants::APP_NAMES[:google_contacts]}'")
				google_account_ids.each do |goog_acc_id| 
					SidekiqWorker.enqueue(Integrations::GoogleContactImport, {:sync_type=>::SyncType::SYNC_CONTACTS,:google_account_id=>goog_acc_id["id"],:account_id=>goog_acc_id["account_id"]})
				end
    end   
  end

end