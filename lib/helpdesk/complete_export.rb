# frozen_string_literal: true
module Helpdesk
  class CompleteExport
    include HashUtil
    include SecurityNotification
    include Export::Util

    attr_accessor :current_context, :entity_type, :email

    def initialize(args = {})
      @entity_type = args[:entity_type]
      @email = args[:email]
      @current_context = Account.current.workspaces_from_cache_by_display_ids[args[:workspace_id]]
      @current_context.make_current
    end

    def perform_export_completion
      begin
        @current_account ||= Account.current
        set_current_user
        load_data_export
        # return if @data_export.status > DataExport::EXPORT_STATUS[:started]
        I18n.locale = @current_user&.language ? @current_user.language : Account.current.language
        Rails.logger.info "In #{@entity_type} perform_export_completion #{@current_account.id}"
        delete_zip_file(zip_file_path)
        Account.current.workspaces_from_cache.each do |workspace|
          workspace.make_current
          @out_dir = "#{Rails.root}/tmp/#{@current_account.id}/#{workspace.name}"
          FileUtils.mkdir_p(@out_dir)
          # Old S3 Path
          old_s3_path = "#{@current_account.id}/#{workspace.name}/"
          download_files_to_disk(old_s3_path)
          # New S3 Path
          download_files_to_disk
        end
        # getting back to main directory
        @out_dir = "#{Rails.root}/tmp/#{@current_account.id}"
        @current_context.make_current
        zip_all_files(zip_file_path)
        Rails.logger.info "After zipping files #{@entity_type}"
        update_export_entry(DataExport::EXPORT_STATUS[:file_created])
        upload_attachment
        update_export_entry(DataExport::EXPORT_STATUS[:file_uploaded])
        deliver_export_email
        Rails.logger.info " After delivering exported files #{@entity_type}"
        delete_zip_file(zip_file_path)
        update_export_entry(DataExport::EXPORT_STATUS[:completed])
        notify_admin # if restricted group or WS present
        remove_hash_values
        Rails.logger.info "After completing perform_export_completion #{@entity_type}"
        perform_archived_data_export if Account.current.archived_ticket_export? && Account.current.ticket_archival?
      rescue => err
        load_data_export
        error_msg = "#{err.message}\n #{err.backtrace.join("\n")}"
        @data_export.terminated!(error_msg)
        remove_hash_values
        if Rails.env.production?
          DataExportMailer.data_export_failure({
            subject: "Data Export terminated for #{Account.current.full_domain}",
            to: @email,
            bcc: "fs-nights-watch-alert-aaaafurdecxjje7vcx2txtk6au@fwbuzz.slack.com",
            content: "Your data export initiated on #{@data_export.created_at} has been terminated due to some internal issues. Please check with Support team."
          }).deliver_custom
        end
        Rails.logger.info "Exception in perform_export_completion for acc/ws: #{@current_account.id}/#{@current_context.id} due to #{error_msg}"
        NewRelic::Agent.notice_error(err, { error_msg: error_msg })
      ensure
        I18n.locale = I18n.default_locale
      end
    end

    private

    def set_current_user
      @current_user = (Account.current&.user_emails.user_for_email(@email)).make_current
    end

    def zip_file_path
      @out_dir = (Rails.root.join('tmp') + @current_account.id.to_s).to_s
      File.join("#{@out_dir}.zip")
    end

    def delete_zip_file(zip_file_path)	# Deleting the Zip file and the Directory if exists
      return unless File.exist?(@out_dir)
      FileUtils.remove_dir(@out_dir, true)
      FileUtils.rm_f(zip_file_path) if File.exist?(zip_file_path)
    end

    def download_files_to_disk(s3_path = "#{ACCOUNT_EXPORT_PREFIX}/#{Account.current.id}/#{Workspace.current.name}/") # Fetching all the files from S3 since we're cleaning up at the beginning
      Rails.logger.info("Processing files from #{s3_path}")
      begin
        s3_objects = CloudAdapter::Storage.find_with_prefix(s3_path, S3_CONFIG[:bucket])
        return if s3_objects.count == 0 # No objects in the path

        Rails.logger.info("Downloading #{s3_objects.count} objects from S3 Path - #{s3_path}")

        s3_objects.each do |object|
          object_key = object.key # <account_id>/Global/Departments.xml OR account_exports/<account_id>/Global/Departments.xml
          dest_path = object_key.gsub("#{ACCOUNT_EXPORT_PREFIX}/", '') # Removing ACCOUNT_EXPORT_PREFIX to store in account's folder in local
          CloudAdapter::Storage.download_object_to_disk(object_key, S3_CONFIG[:bucket], load_destination_path(dest_path))
        end
      rescue => e
        Rails.logger.info("Exception while downloading S3 files from path - #{s3_path} due to #{e.message} - #{e.backtrace.join("\n")}")
      end
    end

    def load_destination_path(path)
      "#{Rails.root}/tmp/#{path}"
    end

    def zip_all_files(zip_file_path)
      failed_files = []
      Zip::File.open(zip_file_path, Zip::File::CREATE) do |zipfile|
        file_list = Dir.glob(@out_dir + '/**/**')
        Rails.logger.info "file_list for account - #{Account.current.id} in #{@out_dir}: #{file_list}"
        file_list.each do |file|
          unless File.exist?(file)
            failed_files << file
            next
          end
          file_name = file.sub("#{@out_dir}/", '')
          zipfile.add(file_name, file)
        end
      end
      Rails.logger.info "Failed to export the following files for account - #{Account.current.id}: #{failed_files.join(', ')}"
    end

    def attachment_attributes(zip_file_path)
      filename = zip_file_path.split('/').last
      {
        content_file_name: filename,
        content_content_type: 'application/octet-stream',
        content_file_size:  File.size(zip_file_path),
        attachable_id: @data_export.id,
        description: 'export_data',
        attachable_type: 'DataExport'
      }
    end

    def upload_attachment(is_archived = false)
      att = @current_account.attachments.new(attachment_attributes(zip_file_path))
      att.skip_file_type_validation = true
      att.save!
      is_archived ? load_archived_export : load_data_export

      Rails.logger.info "Clearing current data export's existing attachment for acc: #{@current_account.id}" # if present
      @data_export.attachment = att # DELETEs the prev attachment & UPDATEs att's attachable_id, attachable_type & updated_at
      @data_export.save!

      s3_path = Helpdesk::Attachment.s3_path(att.id, att.content_file_name)
      Rails.logger.info "Uploading Zip file to S3 in #{s3_path} for acc: #{@current_account.id}"
      CloudAdapter::Storage.store(s3_path, File.read(zip_file_path), S3_CONFIG[:bucket], { acl: 'private', content_type: att.content_content_type })
    end

    def deliver_export_email
      hash_file_name = digest_hash(@data_export.id.to_s + Time.now.to_f.to_s)
      @data_export.save_hash!(hash_file_name)
      url = Rails.application.routes.url_helpers.download_file_url(@data_export.source, hash_file_name, host: @current_account.host, protocol: 'https')
      DataExportMailer.data_backup({
        email: @email,
        domain: @domain,
        host: @current_account.host,
        url:  url
      }).deliver_custom
    end

    def notify_admin
      has_restricted_groups, has_restricted_workspaces = restricted_groups?, restricted_workspaces?
      return unless has_restricted_groups || has_restricted_workspaces
      subject_translation = 'mailer_notifier.security_notification.data_export.subject'
      emails_to_notify = @current_account.roles.account_admin_role.users.map(&:email)
      emails_to_notify |= @current_account.group_leaders_email_id if has_restricted_groups
      @current_account.workspaces_from_cache.restricted.each { |ws| emails_to_notify |= ws.restricted_workspace_admins } if has_restricted_workspaces
      user = @current_account.users.find_by(email: @email)
      options = {
          has_restricted_groups: has_restricted_groups,
          has_restricted_workspaces: has_restricted_workspaces,
          to_emails: emails_to_notify
      }
      notify_admins(user, subject_translation, 'account_export', [], options)
    end

    def restricted_groups?
      @current_account.secret_groups_enabled? && @current_account.groups_from_cache.any? { |group| group.restricted? }
    end

    def restricted_workspaces?
      @current_account.workspaces.any? { |workspace| workspace.restricted? }
    end

    def update_export_entry(export_status)
      @data_export.update(status: export_status)
    end

    def perform_archived_data_export
      Rails.logger.info("Archived Data export started - #{@current_account}")
      execute_lego_export_api
    end

    def execute_lego_export_api
      begin
        headers = Lego::ArchivedEntity.safe_send(:request_headers)
        lego_entity_id = Account.current.ticket_archival_lego_entityid_from_cache
        request_url = LEGO_CONFIG["lego_url"] + "/#{lego_entity_id}/records/export"
        response = RestClient.post(request_url, {}, headers)
        res_data = JSON.parse(response.body)
        if !res_data['job_id'].nil?
          meta_data = {
            export_type: 'account'
          }
          archived_data_backup = @current_account.data_exports.new(
            user_id: @current_user.try(:id),
            source: DataExport::EXPORT_TYPE[:archived_backup],
            token: res_data['job_id'],
            meta: meta_data.to_json
          )
          archived_data_backup.save
        end
        Rails.logger.info("EntityId - #{lego_entity_id} -- #{Account.current.id} Lego Account Export API response: #{res_data.inspect}")
      rescue => e
        Rails.logger.error("EntityId - #{lego_entity_id} -- #{Account.current.id} Exception while execution Lego Export API #{e.message}")
      end
    end
  end
end
