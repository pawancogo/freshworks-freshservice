class Import::Contact < BaseWorker

 sidekiq_options queue: :contact_import

  def perform(args)
  	acc = Account.fetch_by_id(Account.current.id)
  	if $redis_others.get("BLOCK_CONTACT_IMPORT")
  		raise "Spam Account" if (!$redis_others.get("ACCOUNT_WHITELIST:%{account_id}" % {:account_id => acc.id}) and acc.subscription.trial? and (acc.created_at > 1.day.ago))
    end
    WorkspaceStrategies::Helpers::Contact.fetch('import_worker').new(args).import # modified the class for ITIL
  end
  
end