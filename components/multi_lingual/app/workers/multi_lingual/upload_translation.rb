# frozen_string_literal: true
module MultiLingual
  class UploadTranslation < BaseWorker
    sidekiq_options queue: :multi_lingual

    include MultiLingual::CommonConstants
    include Helpdesk::Utils::LocaleMethods
    include Export::Util

    UPLOAD_SERVICE_HANDLER = {
      service_catalog: ServiceCatalog::Translations::UploadService
    }

    def perform(args)
      set_current_workspace(args[:workspace_id])
      set_current_user(args)
      set_locale
      @language_entity = @workspace.language_mappings.find_by(id: args[:lang_entity_id])
      @language_code = @language_entity.language
      @attachment_ids = args[:attachments]
      process_uploaded_files
      file_path = build_error_file if @all_attachment_errors.present?
      deliver_email(file_path)
    end

    private

    def current_user
      User.current
    end

    def current_account
      Account.current
    end

    def set_current_workspace(display_id)
      @workspace = current_account.workspaces.find_by(display_id: display_id)
      @workspace.make_current
    end

    def process_uploaded_files
      begin
        @all_attachment_errors = {}
        attachment_file_name = ''
        @language_entity.attachments.where(id: @attachment_ids).each do |attachment|
          attachment_file_name = attachment.content_file_name
          error_hash = process_translation(attachment)
          @all_attachment_errors[attachment_file_name] = error_hash unless error_hash.empty?
        end
        update_language_entity_status(:uploaded)
      rescue => e
        @all_attachment_errors[attachment_file_name] = {'invalid_data_present' => ["#{e.message}"] }
        update_language_entity_status(:failed)
        Rails.logger.error "Upload Translation failed for language_entity: #{@language_entity.id} due to #{e.message} with #{e.backtrace.join('\n')}"
      end
    end

    def process_translation(attachment)
      parsed_yaml_data = read_file_from_s3(attachment)
      upload_service_handler = UPLOAD_SERVICE_HANDLER[@language_entity.module_type.to_sym].new(parsed_yaml_data: parsed_yaml_data, language_entity: @language_entity)
      upload_service_handler.call
      upload_service_handler.attachment_errors
    end

    def read_file_from_s3(attachment)
      s3_path = Helpdesk::Attachment.s3_path(attachment.id, attachment.content_file_name)
      file_content = CloudAdapter::Storage.read(s3_path, S3_CONFIG[:bucket])
      YAML.safe_load(file_content)
    end

    def deliver_email(file_path = nil)
      email_args = {
        user: current_user,
        language: Language.by_code(@language_code).name,
        type: @all_attachment_errors.blank? ? :upload : :upload_failure,
        file_path: file_path
      }
      email_args[:subject] = I18n.t('multi_lingual.email.failure.failure_subject') if @all_attachment_errors.present?
      MultiLingualMailer.send(:send_mail, email_args).deliver_custom
    end

    def update_language_entity_status(status)
      @language_entity.status = UPLOAD_FILE_STATUS[status]
      @language_entity.save!
    end

    def build_error_file
      csv_string = CSVBridge.generate do |csv|
        @all_attachment_errors.each do |file_name, errors|
          errors.each do |key, error_msgs|
            error_msgs.each do |msg|
              csv << [file_name, key, msg]
            end
          end
        end
      end
      csv_header = "#{UPLOAD_ERROR_ATTACHMENT_HEADERS[0]}, #{UPLOAD_ERROR_ATTACHMENT_HEADERS[1]}, #{UPLOAD_ERROR_ATTACHMENT_HEADERS[2]}\n"
      csv_string = csv_header + csv_string
      write_to_error_file(csv_string)
    end

    def write_to_error_file(string)
      create_file('csv', string, 'upload_translation', "#{@language_entity.id}_upload_translation_#{Time.zone.now.strftime("%Y%m%d%H%M%S")}")
    end
  end
end
