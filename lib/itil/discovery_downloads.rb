class Itil::DiscoveryDownloads
	def initialize(args)
		@current_account = args[:account]
		@os_type         = args[:os_type]
		@discovery_type  = args[:discovery_type]
		@version         = args[:version]
		@download_src    = args[:src]
		@src_bucket		 = args[:src_bucket] || Cmdb::ProbeDetails::BUCKET # Default to old S3 bucket for backward compatibility
    @output_s3_bucket = S3_CONFIG[:assets_discovery_bucket]
	end

	def update_installer_file
    if @os_type == 'windows'
      move_signed_installer
    else
      io = CloudAdapter::Lambda.invoke({payload: lambda_payload, function_name: LAMBDA_FUNCTIONS["modify_#{@os_type}_#{@discovery_type}".to_sym]})
      raise io.payload.read if io.function_error
    end
    rescue => e
      NewRelic::Agent.notice_error(e, {custom_params: {account_id: @current_account.id, description: "Error occoured while running the lambda function #{LAMBDA_FUNCTIONS["modify_#{@os_type}_#{@discovery_type}".to_sym]}"}})
    end

	private

		def lambda_payload
			payload = { account_id: @current_account.id.to_s,
				account_uri: "https://#{@current_account.full_domain}",
				registration_key: @current_account.send("registration_key", @discovery_type.to_sym, @os_type),
				src: @download_src,
        output: installer_file,
        output_s3_bucket: @output_s3_bucket,
				src_s3_bucket: @src_bucket,
				current_region: PodConfig["CURRENT_REGION"]
			}
			payload.merge!({ discovery_type: @discovery_type.titleize }) if @os_type.eql?('windows')
			payload.to_json
		end

		def installer_file
			"#{@current_account.id}/fs-#{@os_type}-#{@discovery_type}-#{@version}.#{Cmdb::Discovery::Constants::INSTALLERS[@os_type]}"
		end

  def source_file
    "#{@discovery_type}/win-installer-#{@version}.msi"
  end

  def move_signed_installer
    file_data = CloudAdapter::Storage.read(source_file , @src_bucket, { region: PodConfig['GLOBAL_REGION'] })
    CloudAdapter::Storage.store(installer_file, file_data, @output_s3_bucket, { region: PodConfig['CURRENT_REGION'] })
  end
end
