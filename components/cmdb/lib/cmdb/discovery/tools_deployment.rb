require 'aws-sdk-cloudfront'
class Cmdb::Discovery::ToolsDeployment
	S3_CONSTANTS = {
		buckets: {
			staging: 'fstools-staging',
			production: 'fstools-production'
		},
		folders: {
			:probe => 'probe',
			:agent => 'agent',
			:archive => 'archived'
		},
		:test_accounts => ["eucentral","eucblue1","eucblue2","eucblue3","eucblue4","usblue3","usblue8","usblue13","indjuly02","indjuly05","indjuly09","indjune28","indjun21","aujuly02","aujuly05","aujuly09","aujun21","aujun28"],
		linux_installer_script: "FS-Linux-Agent.py",
		cdn_distribution_id: Cmdb::ProbeDetails::CDN_DISTRIBUTION_ID
	}

	TOOLS = {
		'win-probe' => 'msi',
		'win-agent' => 'msi',
		'mac-agent' => 'tar.gz',
		'linux-agent' => 'tar.gz'
	}

	def deploy args
		unless Rails.env.production?
			puts "Cannot execute this script. This is not production environment."
			return
		end
		production_bucket = S3_CONSTANTS[:buckets][:production]
		staging_bucket = S3_CONSTANTS[:buckets][:staging]
		args[:tools].each do |disc_tool|
			unless TOOLS[disc_tool]
				puts "The tool #{disc_tool} is not supported now"
				next
			end
			deploy_for = args[:deploy_for].to_sym
			tool_folder = S3_CONSTANTS[:folders][disc_tool.split("-")[1].to_sym]
			tool_type = disc_tool.split("-")[0]
			manifest_path = "#{tool_folder}/#{tool_type}-manifest.json"
			is_deployed = false
			unless CloudAdapter::Storage.exists?(manifest_path, staging_bucket)
				puts "#{staging_bucket}/#{manifest_path} is not exists, go to next."
				next
			end

			src_manifest_hash = JSON.parse(CloudAdapter::Storage.read(manifest_path, staging_bucket))
			new_prod_ver = src_manifest_hash['ProductVersion']
			installer_path = "#{tool_folder}/#{tool_type}-installer-#{new_prod_ver}.#{TOOLS[disc_tool]}"

			if (deploy_for == :all_accounts)
				if CloudAdapter::Storage.exists?(installer_path, production_bucket)
					unless CloudAdapter::Storage.exists?(manifest_path, production_bucket)
						puts "Aborting deployment manifest file(#{production_bucket}/#{manifest_path}) doesn't exists. So proceed with next tool."
						next
					end
					dest_manifest_hash = JSON.parse(CloudAdapter::Storage.read(manifest_path, production_bucket))
					dest_manifest_hash["AvailableTo"] = "*"
					CloudAdapter::Storage.store(manifest_path, dest_manifest_hash.to_json, production_bucket, {acl: "public-read"})
					puts "*** #{disc_tool} deployed for all accounts Successfully."
					old_prod_ver = dest_manifest_hash['OldVersion']
					if old_prod_ver
						archive "#{tool_folder}/#{tool_type}-installer-#{old_prod_ver}.#{TOOLS[disc_tool]}"
						is_deployed = true
					else
						puts "Deployment failed as it unable to find the old version in manifest file.  So proceed with next tool"
					end
				else
					puts "Deployment failed as it unable to find the installer file in #{production_bucket}/#{installer_path}.  So proceed with next tool"
				end
			else
				puts "*****  Deploying #{disc_tool} in production  *****"
				dest_manifest_hash = JSON.parse(CloudAdapter::Storage.read(manifest_path, production_bucket)) if CloudAdapter::Storage.exists?(manifest_path, production_bucket)
				old_prod_ver = dest_manifest_hash['ProductVersion'] if dest_manifest_hash
				puts "old prod version - #{old_prod_ver}"
				if old_prod_ver && Gem::Version.new(old_prod_ver) >=  Gem::Version.new(new_prod_ver)
					puts "Version of the #{disc_tool} production is greater than or equal to which is staging, so proceed with next tool"
					next
				end
				src_manifest_hash["AvailableTo"] = S3_CONSTANTS[:test_accounts]
				puts "Copying Installer #{installer_path}"
				is_copied = copy_file installer_path,installer_path,staging_bucket,production_bucket
				unless is_copied
					puts "Aborting deployment - unable to copy installer(#{installer_path}) from (#{staging_bucket}) to (#{production_bucket})"
					next
				end
				puts "Copying Manifest"
				CloudAdapter::Storage.store(manifest_path, src_manifest_hash.to_json, production_bucket, {acl: "public-read"})
				if CloudAdapter::Storage.exists?(manifest_path, production_bucket)
					if disc_tool.eql?("linux-agent")
						puts "Copying Linux Installer Script"
						script_file_path = "#{tool_folder}/#{S3_CONSTANTS[:linux_installer_script]}"
						puts "Going to archive linux installer script file"
						archive script_file_path
						script_content = CloudAdapter::Storage.read(script_file_path, staging_bucket)
						script_content.gsub!("https://fstools.freshasset.com", "https://fstools.freshservice.com")
						CloudAdapter::Storage.store(script_file_path, script_content, production_bucket, {acl: "public-read"})
						puts "script file(#{S3_CONSTANTS[:linux_installer_script]}) deployed successfully"
					end
					puts "Successfully deployed #{disc_tool} production for (#{S3_CONSTANTS[:test_accounts]}) accounts"
					is_deployed = true
				else
					puts "Deployment failed as it could not copy manifest file #{staging_bucket}/#{manifest_path} from staging"
				end
			end
			invalidate_cdn S3_CONSTANTS[:cdn_distribution_id] if is_deployed
		end
		puts "Exit"
	rescue => e
		puts "Error while deploying #{e.message} \n #{e.backtrace.join("\n")}"
	end

	def copy_file src_file_path,dest_file_path,src_bucket,dest_bucket,is_forced = false
		if CloudAdapter::Storage.exists?(src_file_path, src_bucket)
			if CloudAdapter::Storage.exists?(dest_file_path, dest_bucket) && !is_forced
				puts "Abort copy - file(#{dest_bucket}/#{dest_file_path}) already exists."
			else
				dest_file = CloudAdapter::Storage.get_object(dest_file_path, dest_bucket)
				CloudAdapter::Storage.copy(dest_file, src_bucket, src_file_path, {acl: "public-read"})
				puts "Successfully copied"
				return true
			end
		else
			puts "Abort copy - file(#{src_bucket}/#{src_file_path}) not exists."
		end
		return false
	end

	def invalidate_cdn distribution_id
		resp = CloudAdapter::Cdn.create_invalidation(distribution_id, { # required
			paths: { # required
					quantity: 1, # required
					items: ["/*"],
			},
			caller_reference: Time.now.to_s, # required
		})
		retries = 25#times
		retry_buffer = 20#seconds
		i=0
		while i<retries
		sleep(20.seconds)
		resp = CloudAdapter::Cdn.get_invalidation(distribution_id, resp.invalidation.id)
			if resp.invalidation.status == "Completed"
				puts "Invalidation Completed successfully..."
				break
			end
			i += 1
		end
	end

	def archive file_path
		puts "Going to archive file #{file_path}"
		file_obj = CloudAdapter::Storage.get_object(file_path, S3_CONSTANTS[:buckets][:production])
		CloudAdapter::Storage.move(file_obj, S3_CONSTANTS[:buckets][:production], "#{S3_CONSTANTS[:folders][:archive]}/#{file_path}")
		puts "Archived successfully.  The file #{file_path} has been moved to the folder archive"
	end
end
