	class Import::Zen::ZenStatusWorker < Struct.new(:params)
	include Import::Zen::Redis
	include Import::Constants
	include Import::Servicenow::CommonFunctions
	include Import::ExportLogs
	include Import::CommonFunctions

	attr_accessor :status

	def initialize(parameters={})
		self.status = BaseRedis::SpamWatcher.get_full_hash(Import::Constants.import_status_hash)
    self.params = parameters
	end
    
	def perform
		begin
		    current_account = Account.current
		    validate_source(params[:source])
        attach_url_expired = get_attachment_msgs[:attach_url_expired] unless csv_import?
        import_completed = csv_import? ? queue_size("import_queue", current_account.id) == 0 : ws_import_completed?(current_account.id) if !attach_url_expired
		    if attach_url_expired || import_completed
		      BaseRedis::SpamWatcher.hdel(Import::Constants::IMPORT_SET, current_account.id)
		      BaseRedis::SpamWatcher.remove_key(field_mapping_key(params[:source])) unless csv_import? # No field_mapping_key for File to FS import
		      attachment_failed = get_attachment_msgs[:attachment_failed] unless attach_url_expired
		      load_import
		      assign_values
		      @file_path = export_import_logs(params)
		      @data_import.try(:destroy)
		      admin_user = AdminUser.find(params[:current_user_id])
		      Admin::DataImportMailer.freshservice_import_summary({ user: admin_user,
		        domain: current_account.full_domain,
		        source: params[:source],
		        status: ((attach_url_expired || attachment_failed) ? :Failed : :Successful),
		        item: :attachment,
		        message: attach_url_expired ? attach_url_expired : attachment_failed,
		        file_path:  @file_path
		      }).deliver_custom
					process_imported_tags
		      delete_fiter_params current_account.id
		      if import_completed
		      	data = {source: params[:source], import_date: Time.zone.now.to_s, pod: PodConfig['CURRENT_POD']}
            import_status = esm_freshservice_import? ? @get_esm_status_hash : status
		      	track_import_in_heap(current_account, admin_user, data.merge(import_status).compact)
		      end
		    else
          SidekiqWorker.enqueue_at(10.minutes.from_now, Import::Zen::ZendeskImportStatus, params)
		    end
		rescue => e
			Rails.logger.info "Exception in ZenStatusWorker due to:- #{e.message}"
		end
	end

	protected
	
		def completed?(account_id)
			nodes = JSON.parse(status['nodes'])
			nodes.each do |node|
        return false if esm_freshservice_import? && status[node].blank?
				if status[node].present? && status[node].to_i != Admin::DataImport::ZEN_IMPORT_STATUS[:completed]
					Rails.logger.info "#{node} import incomplete with status: #{status[node]} for account: #{account_id}"
					return false
				# For FS to FS import, all itil modules can have attachment. So the attachment check should be included for
				# Fs to Fs import to confirm the import completion
				elsif status[node].present? && PCR.include?(node.singularize)
					unless attachment_completed?(account_id)
						Rails.logger.info "Attachment import incomplete for #{node} for account: #{account_id}"
						return false
					end
				elsif status[node].present? && node.eql?('ticket')
					unless (@ticket_status = ticket_completed?(account_id)) && (@att_status = attachment_completed?(account_id))
						Rails.logger.info "Ticket or Attachment import incomplete [#{@ticket_status}, #{@att_status}] for account: #{account_id}"
						return false
					end
				end
			end
			return true
		end

    def ws_import_completed?(account_id)
      return completed?(account_id) unless esm_freshservice_import?
      params[:workspace_ids].each do |ws_display_id|
        self.status = BaseRedis::SpamWatcher.get_full_hash(import_status_hash(params[:source], ws_display_id))
        return false unless completed?(account_id)
      end
      true
    end

    def get_attachment_msgs
      @get_attachment_msgs ||= begin
        import_attachment_failed_msg = ''
        import_attachment_url_expired = ''
        @get_esm_status_hash = {}
        if esm_freshservice_import?
          params[:workspace_ids].each do |ws_display_id|
            import_attachment_url_expired += BaseRedis::SpamWatcher.get_value_from_hash_key(import_status_hash(params[:source], ws_display_id), 'import_attachment_expired').to_s
            import_attachment_failed_msg += BaseRedis::SpamWatcher.get_value_from_hash_key(import_status_hash(params[:source], ws_display_id), 'import_attachment_failed').to_s if import_attachment_url_expired.blank?
            @get_esm_status_hash[ws_display_id] = BaseRedis::SpamWatcher.get_full_hash(import_status_hash(params[:source], ws_display_id))
          end
        else
          import_attachment_url_expired = BaseRedis::SpamWatcher.get_value_from_hash_key(import_status_hash(params[:source]), 'import_attachment_expired')
          import_attachment_failed_msg = BaseRedis::SpamWatcher.get_value_from_hash_key(import_status_hash(params[:source]), 'import_attachment_failed').to_s unless import_attachment_url_expired
        end
        { attach_url_expired: import_attachment_url_expired.presence, attachment_failed: import_attachment_failed_msg.presence}
      end
    end

		def validate_source(source)
			return if Admin::DataImport::IMPORT_TYPE.key?(source&.to_sym)
			raise "Invalid source found: #{source}"
		end

	  	def csv_import?
		    params[:source] == "csv"
		end 

    def esm_freshservice_import?
    	params[:source]&.to_sym.eql?(:freshservice)
    end

		def ticket_completed?(account_id)
			# removed  validation (status["total_tickets"].to_i != 0) because fd-fs/fs-fs import without tickets
			(status["tickets_completed"].to_i >= status["total_tickets"].to_i && queue_size("import_queue" , account_id) == 0 )
		end

		def attachment_completed?(account_id)
			(status["attachments_completed"].to_i >= status["attachments_queued"].to_i && queue_size("import_attachment" , account_id) == 0)
		end

		def current_agent
			Account.current.agents.find(status['current_user'])
		end

		def process_imported_tags
			begin
				tag_ids = BaseRedis::SpamWatcher.smembers(import_tag_key)
				return if tag_ids.blank?

				tag_ids.each_slice(500) do |tag_ids_batch|
					Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3!
					SidekiqWorker.enqueue(UpdateTagUsesCount, { tag_ids: tag_ids_batch })
					BaseRedis::SpamWatcher.srem(import_tag_key, tag_ids_batch)
				end
				BaseRedis::SpamWatcher.remove_key(import_tag_key)
			rescue => e
				Rails.logger.tagged('BulkTagUpdateFailure') { Rails.logger.error("Exception while procesing imported tags:- #{e.message}") }
			end
		end

		def load_import
          @data_import ||= Account.current.safe_send("#{params[:source]}_import")
		end

		def assign_values
		  params[:display_id] = @data_import.id
		  params[:since] = (@data_import.created_at.to_f * 1000).to_i
		  params[:before] = (Time.now.utc.to_f * 1000).to_i
		  params[:module_name] = :import_log
		end
end