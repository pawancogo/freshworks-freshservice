class Cmdb::ProbeWorker < BaseWorker
	sidekiq_options queue: :probe

	include Helpdesk::ToggleEmailNotification
	include Cmdb::Client::DiscoveryErrors

	def perform(args)
		account = Account.current
		args = HashWithIndifferentAccess.new(args)
		probe = account.probes.visible.where(active: true).find_by(id: args[:probe_id])
		return unless probe.present?
		author = args[:is_sccm_request] ? Cmdb::CmdbHelper::SCCM_PROBE_AUTHOR : Cmdb::CmdbHelper::PROBE_AUTHOR
		RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[author]
		if args[:sync] == 'asset'
			Rails.logger.info("ITAM basic features are not accessible when ITAM advanced mode is enabled | account: #{account.id} and probe: #{args[:probe_id]}") and return if Account.current.itam_advanced?
			Thread.current[:scanned] = true
      # params key presence check is for backward compatibility. Needs to be removed later
      args[:params] = payload_from_s3(args[:sync], "#{Cmdb::Discovery::Constants::PROBE_ASSET_PAYLOAD_PATH}/#{account.id}/#{args[:uuid]}") unless args.key?(:params)
			ci = Cmdb::Client::DiscoveryHandler.new({current_account: account, discovery_data: args[:params]['items'].last, probe: probe, sccm_request: args[:is_sccm_request], is_cloud_discovery: args[:is_cloud_discovery], cloud_asset_id: args[:asset_id], process_sw: args[:process_sw] }).process_data
			begin
				ci.publish_to_rabbitmq("cmdb",Thread.current[:etl_action]) if ci
			rescue => e
				NewRelic::Agent.notice_error(e, :account_id => account.id, :params => args, :description => "Reports Exception during CI::Probe push.")
				HelpdeskReports::Logger.log("Reports Exception during CI::Probe push",e)
			ensure
				Thread.current[:scanned] = nil
				Thread.current[:etl_action] = nil
			end
		elsif args[:sync] == 'user'
      args[:params] = payload_from_s3(args[:sync], "#{Cmdb::Discovery::Constants::PROBE_USER_PAYLOAD_PATH}/#{account.id}/#{args[:uuid]}") unless args.key?(:params)
			begin
				disable_user_activation(account)
				create_user_object = Cmdb::Client::CreateUser.new(account, probe)
				user = args[:params]["users"].first
				user.symbolize_keys
				create_user_object.create_ad_user(user)
			ensure
				enable_user_activation(account)
			end
		elsif args[:sync].eql?('asset-audit')
			Rails.logger.info("ITAM basic features are not accessible when ITAM advanced mode is enabled | account: #{account.id} and probe: #{args[:probe_id]}") and return if Account.current.itam_advanced?
			Cmdb::Client::DiscoveryHandler.new({current_account: account, discovery_data: args[:params]['items'].last, probe: probe, asset_audit_request: true}).process_data
		end

	rescue => e
		Rails.logger.error("Error during the discovery #{args[:sync]} for the account #{account.full_domain}, UUID: #{args[:uuid]}, Message: #{e.message}, Trace: #{e.backtrace.take(15).join("\n")}")
		NewRelic::Agent.notice_error(e, { account_id: account.id, description: "Error while creating #{args[:sync]} through probe. UUID: #{args[:uuid]}" }) unless e.kind_of?(DiscoveryError)
	ensure
		# as soon as most of the probe are migrated to 4.1 or above we can remove this ensure block completely.  Till then last refreshed time will be updated once per hour for the probe version lesser than 4.1.0.
		probe.update(last_refreshed: Time.zone.now) if probe.present? && probe.version.to_f < 4.1 && probe.last_refreshed.present? && (probe.last_refreshed.utc < (Time.zone.now.utc - 1.hour))
	end

  private

  def payload_from_s3(sync_type, payload_path)
    begin
      response = CloudAdapter::Storage.read(payload_path, S3_CONFIG[:assets_discovery_bucket])
      JSON.parse(response)
    rescue => e
      Rails.logger.error "Error while reading probe payload from S3. Sync type: #{sync_type}, account: #{Account.current.id}, error: #{e.message}"
      raise e
    end
  end
end
