# frozen_string_literal: true
module Itil
  module ExportCommonMethods
    private

    ACCEPTED_FILE_FORMATS = %w(csv xls xlsx).deep_freeze

    def initialize_params
      @export_type = export_params[:export_type].singularize
      export_params.symbolize_keys!
      export_params[:format] = ACCEPTED_FILE_FORMATS[0] unless ACCEPTED_FILE_FORMATS.include? export_params[:format]
    end

    def init_workspace_context
      @current_workspace = Account.current.workspaces.find_by(display_id: export_params[:workspace_id]) || Workspace.primary_workspace
    end

    def set_current_user(user_id)
      user = Account.current.users.find(user_id)
      user.make_current
      TimeZone.set_time_zone
    end

    def check_and_create_export
      limit_data_exports
      @data_export = Account.current.data_exports.new(
        source: DataExport::EXPORT_TYPE[@export_type.to_sym],
        status: DataExport::EXPORT_STATUS[:started],
        user_id: User.current.try(:id)
      )
      @data_export.save
    end

    def limit_data_exports
      acc_itil_export = User.current.data_exports.of_type(@export_type)
      acc_itil_export.first.destroy if acc_itil_export.count >= DataExport::TICKET_EXPORT_LIMIT
    end

    def update_itil_export_batch_status(batch, status)
      Rails.logger.info "update_itil_export_batch_status : #{batch}, #{status}"
      batch_key = batch_export_redis_key('ItilBatchExport', batch)
      BaseRedis::SpamWatcher.add_to_hash_with_expiry(@data_export.itil_export_batch_status_hash, batch_key, status)
    end

    def batch_export_redis_key(module_name, batch)
      "#{module_name}_#{batch}"
    end

    # Mail export util methods starts here.
    def send_email_on_failure
      DataExportMailer.data_export_failure({
        from: Helpdesk::EMAIL[:from],
        subject: I18n.t('export_data.export_failure', domain: Account.current.full_domain),
        to: User.current.email,
        content: I18n.t('export_data.ticket_export.failure_error_presence')
      }).deliver_custom
    end

    def send_no_export_data_email
      DataExportMailer.no_export_data({
        user: User.current,
        account: Account.current,
        domain: export_params[:portal_url],
        export_type: @export_type,
        start_date: (export_params[:start_date]).to_date,
        end_date: (export_params[:end_date]).to_date,
        export_params: export_params.merge({ from_email: get_from_email })
      }).deliver_custom
      @data_export.destroy
    end

    def deliver_export_email
      DataExportMailer.data_export({
        user: User.current,
        workspace: get_current_workspace,
        domain: export_params[:portal_url],
        url: hash_url(export_params[:portal_url] || Account.current.host),
        export_type: @export_type,
        start_date: (export_params[:start_date]).to_date,
        end_date: (export_params[:end_date]).to_date,
        account: Account.current,
        export_params: export_params.merge({ from_email: get_from_email })
      }).deliver_custom
    end

    def get_from_email
      get_current_workspace.default_friendly_email
    end

    def get_current_workspace
      # Handling for global WS
      @current_workspace.global? ?
        Account.current.workspaces_from_cache_by_display_ids[Workspace.primary_workspace_display_id] :
        @current_workspace
    end
    # Mail export util methods ends here.

    # Export file related util methods starts here.
    def get_files_from_s3
      BaseRedis::SpamWatcher.get_full_hash(get_batch_status_hash).each do |key, _val|
        begin
          batch_no = key.split('_').last
          file_format = export_params[:format].eql?('xls') ? 'xlsx' : export_params[:format]
          source_data = CloudAdapter::Storage.get_bucket(S3_CONFIG[:bucket], { region: S3_CONFIG[:region] })
          source_data = source_data.object(load_source_key(batch_no, file_format))
          destination_path = load_destination_file_path(batch_no, file_format)
          FileUtils.mkdir_p(local_files_path) unless File.exist?(local_files_path)
          source_data.get(response_target: destination_path)
        rescue => e
          Rails.logger.info "Error in file download #{e.message}"
        end
      end
    end

    def upload_attachment
      att = @current_account.attachments.new(attachment_attributes(zip_file_path))
      att.skip_file_type_validation = true
      att.save!
      s3_path = Helpdesk::Attachment.s3_path(att.id, att.content_file_name)
      CloudAdapter::Storage.store(s3_path, File.read(zip_file_path), S3_CONFIG[:bucket], { acl: 'private', content_type: att.content_content_type })
    end

    def attachment_attributes(zip_file_path)
      filename = zip_file_path.split('/').last
      {
        content_file_name: filename,
        content_content_type: 'application/octet-stream',
        content_file_size:  File.size(zip_file_path),
        attachable_id: @data_export.id,
        description: "#{@export_type}_export_data",
        attachable_type: 'DataExport'
      }
    end

    # TODO: Replace this method after adding folder delete in CloudWrapper
    def remove_files_from_s3
      BaseRedis::SpamWatcher.get_full_hash(get_batch_status_hash).each do |key, _val|
        begin
          batch_no = key.split('_').last
          file_format = export_params[:format].eql?('xls') ? 'xlsx' : export_params[:format]
          CloudAdapter::Storage.delete(load_source_key(batch_no, file_format), S3_CONFIG[:bucket])
        rescue => e
          Rails.logger.info "Error in file deletion #{e.message}"
        end
      end
    end

    def delete_local_batch_folder(dir_path)
      Rails.logger.info "Deleting file from #{dir_path} to account #{Account.current.id}"
      FileUtils.rm_rf(dir_path) if File.directory?(dir_path)
    end

    def delete_folder_from_s3(dir_path, s3_path)
      CloudAdapter::Storage.delete(dir_path, s3_path)
    end

    def zip_all_files(zip_file_path)
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        file_list = Dir.glob(local_files_path + '/*')
        file_list.each do |file|
          file_name = File.basename(file)
          zipfile.add(file_name, file)
        end
      end
    end
    # Export file related util methods ends here.

    # File path related util methods starts here.
    def get_storage_path
      "#{@current_account.id}/#{@export_type}_export/#{@data_export.id}/files"
    end

    def load_source_key(batch_no, file_format)
      "#{get_storage_path}/#{get_file_name(batch_no, file_format)}"
    end

    def load_destination_file_path(batch_no, file_format)
      "#{Rails.root}/tmp/#{get_storage_path}/#{get_file_name(batch_no, file_format)}"
    end

    def get_file_name(batch_no, file_format)
      "#{export_module_name}_#{batch_no}.#{file_format}"
    end

    def zip_file_path
      File.join(@out_dir, "#{export_module_name}_Export.zip")
    end

    def local_files_path
      "#{@out_dir}/files"
    end

    def export_module_name
      @export_type.capitalize.pluralize
    end
    # File path related util methods ends here.
  end
end
