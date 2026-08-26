class Integrations::GoogleContactImport < BaseWorker

	sidekiq_options queue: :integrationbg_Worker

	def perform(args)
      google_account = Integrations::GoogleAccount.find_by(id: args[:google_account_id])
      google_contacts_importer = Integrations::GoogleContactsImporter.new(google_account)
      google_contacts_importer.sync_google_contacts args         
  	end

end