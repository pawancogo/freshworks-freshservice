class Cmdb::DiscoveryDownloadsWorker < BaseWorker
	sidekiq_options queue: :discovery_downloads
	
	def perform(args)
		::Itil::DiscoveryDownloads.new(args.merge({:account => Account.current})).update_installer_file
	end
end
