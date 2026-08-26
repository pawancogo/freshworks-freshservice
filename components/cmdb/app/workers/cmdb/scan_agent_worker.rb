class Cmdb::ScanAgentWorker < BaseWorker
	sidekiq_options queue: :scan_agent

	include Cmdb::Client::DiscoveryErrors

	def perform(args)
		account = Account.current
		Rails.logger.info("ITAM basic features are not accessible when ITAM advanced mode is enabled | account: #{account.id} and probe: #{args[:scan_agent_id]}") and return if Account.current.itam_advanced?
		Thread.current[:scanned] = true
		scan_agent = account.scan_agents.find(args[:scan_agent_id])
		# ignore the data pushed before reregistering the agent
		return if scan_agent.status == Itil::ScanAgent::STATUS_CODES[:uninstalled_successfully]
		probe = scan_agent.probe

		args[:params] = payload_from_s3("#{Cmdb::Discovery::Constants::SCAN_AGENT_ASSET_PAYLOAD_PATH}/#{account.id}/#{args[:uuid]}") unless args.key?(:params)

		item = args[:params]["items"].last
			RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR]
	    ci = Cmdb::Client::DiscoveryHandler.new({current_account: account, discovery_data: item, probe: probe, scan_agent: scan_agent, is_agent_discovery: true, is_cloud_discovery: args[:is_cloud_discovery], process_sw: args[:process_sw]}).process_data
	    scan_agent.update(:ci_display_id => ci.display_id, :config_item_id => ci.id ,:updated_at => Time.now) if ci
		begin
			ci.publish_to_rabbitmq("cmdb",Thread.current[:etl_action]) if ci
		rescue => e
			HelpdeskReports::Logger.log("Reports Publish Exception in Cmdb::ScanAgentWorker",e)
		end
	rescue => e
		Rails.logger.error("Error during the discovery for the account #{account.full_domain}, UUID: #{args[:uuid]}, Message: #{e.message}, Device data: #{item}, Trace: #{e.backtrace.take(15).join("\n")}")
		NewRelic::Agent.notice_error(e, { account_id: account.id, item: item, description: "Error while creating device through scan agent. UUID: #{args[:uuid]}" }) unless e.kind_of?(DiscoveryError)
	ensure
		remove_agent_job_key(args)
		Thread.current[:scanned] = nil
		Thread.current[:etl_action] = nil
	end

	def remove_agent_job_key(args)
	    	key = Redis::RedisKeys::SEARCH_KEY % { :account_id => Account.current.id, :klass_name => Itil::ScanAgent, :id => args[:scan_agent_id] }
	   		Search::Job.remove_job_key(key)
  	end

  private

  def payload_from_s3(payload_path)
    begin
      response = CloudAdapter::Storage.read(payload_path, S3_CONFIG[:assets_discovery_bucket])
      JSON.parse(response)
    rescue => e
      Rails.logger.error "Error while reading scan agent payload from S3. Account: #{Account.current.id}, path: #{payload_path}, error: #{e.message}"
      raise e
    end
  end
end
