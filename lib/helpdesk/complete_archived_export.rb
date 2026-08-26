# frozen_string_literal: true
module Helpdesk
  class CompleteArchivedExport < Helpdesk::CompleteExport
    def initialize(args = {})
      @entity_type = args[:entity_type]
      @email = args[:email]
      @current_account ||= Account.current
      set_current_user
    end

    def perform_export_completion
      begin
        load_archived_export
        I18n.locale = @current_user&.language ? @current_user.language : Account.current.language
        Rails.logger.info "In #{@entity_type} perform_export_completion #{@current_account.id}"
        delete_zip_file(zip_file_path)
        @out_dir = "#{Rails.root}/tmp/#{@current_account.id}"
        get_files_from_s3
        zip_all_files(zip_file_path)
        Rails.logger.info "After zipping Archived files #{@entity_type}"
        update_export_entry(DataExport::EXPORT_STATUS[:file_created])
        upload_attachment
        update_export_entry(DataExport::EXPORT_STATUS[:file_uploaded])
        deliver_export_email
        Rails.logger.info " After delivering archived exported Archivedfiles #{@entity_type}"
        delete_zip_file(zip_file_path)
        update_export_entry(DataExport::EXPORT_STATUS[:completed])
        notify_admin # if restricted group
        remove_archived_hash_values
        Rails.logger.info "After completing archived perform_export_completion #{@entity_type}"
      rescue => err
        load_archived_export
        @data_export.terminated!(err.message)
        remove_archived_hash_values
        Rails.logger.error "Exception in perform_archived_export_completion for acc: #{@current_account.id} due to #{err.message}"
      ensure
        I18n.locale = I18n.default_locale
      end
    end

    private

    def get_files_from_s3
      source_data = CloudAdapter::Storage.get_bucket(S3_CONFIG[:bucket], { region: S3_CONFIG[:region] })
      files_hash = BaseRedis::SpamWatcher.get_full_hash(archived_file_key)
      Rails.logger.info "Archived_file_key: #{files_hash}"
      files_hash.each do |entity, count|
        count = count.to_i
        if count.zero? # No Records
          transfer_files_from_s3(source_data, entity, 0)
        else
          for file_no in 0..count
            transfer_files_from_s3(source_data, entity, file_no)
          end
        end
      end
    end

    def load_source_key(entity, file_no = nil)
      "#{@current_account.id}/#{entity}_#{file_no}.xml"
    end

    def load_destination_file_path(entity, file_no = nil)
      if file_no.to_i.zero?
        # single batch modules
        "#{root_file_path}/#{entity}.xml"
      end
      # multi-batch modules
      "#{root_file_path}/#{entity}_#{file_no}.xml"
    end

    def deliver_export_email
      return if @data_export.completed?
      hash_file_name = digest_hash(@data_export.id.to_s + Time.now.to_f.to_s)
      @data_export.save_hash!(hash_file_name)
      url = Rails.application.routes.url_helpers.download_file_url(@data_export.source, hash_file_name, host: @current_account.host, protocol: 'https')
      DataExportMailer.archived_data_backup({
        email: @email,
        domain: @domain,
        host: @current_account.host,
        url:  url
      }).deliver_custom
    end
  end
end
