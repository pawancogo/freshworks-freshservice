# frozen_string_literal: true
module MultiLingual
  class DownloadTranslationTemplate < BaseWorker
    sidekiq_options queue: :multi_lingual

    include Export::Util
    include Helpdesk::Utils::LocaleMethods
    include MultiLingual::CommonConstants

    DOWNLOAD_SERVICE_HANDLER = {
      service_catalog: ServiceCatalog::Translations::DownloadService
    }

    def perform(args)
      set_current_user(args)
      set_current_workspace(args[:workspace_id])
      set_locale
      @download_type = args[:download_type].to_i
      load_language_entity(args[:language])
      @files_meta = generate_translation_changes(args[:module_type].to_sym)
      download_url = build_file_content
      deliver_email(download_url)
    end

    private

    def generate_translation_changes(mod_name)
      handler = DOWNLOAD_SERVICE_HANDLER[mod_name]
      handler.call(download_type: @download_type, language_entity: @language_entity || nil)
    end

    def set_current_workspace(display_id)
      @workspace = Account.current.workspaces.find_by(display_id: display_id)
      @workspace.make_current
    end

    def current_user
      User.current
    end

    def current_workspace
      Workspace.current
    end

    def load_language_entity(lang_code)
      return if master_download?
      raise StandardError.new('Invalid Language') if Language.by_code(lang_code).blank?
      @language_code = lang_code
      @language_entity = current_workspace.language_mappings.find_by(language: @language_code)
    end

    def build_file_content
      file_path = create_zip_file
      create_attachment(file_path)
    end

    def create_zip_file
      file_list = []
      @files_meta.each do |_file_no, data_hash|
        file_list << create_file('yml', data_hash.deep_stringify_keys.to_yaml, DOWNLOAD_TYPE_BY_ID[@download_type].to_s, "multi_lingual_#{SecureRandom.hex(8)}")
      end
      return file_list[0] if @files_meta.length.eql?(1)
      zip_file_path = generate_file_path(DOWNLOAD_TYPE_BY_ID[@download_type].to_s, 'zip', 'multi_lingual')
      zip_files(zip_file_path, file_list)
      remove_zip_file_list(file_list)
      zip_file_path
    end

    def create_attachment(file_path)
      attachment = Account.current.attachments.new(attachment_attributes(file_path))
      attachment.skip_file_type_validation = true
      attachment.save!
      s3_path = Helpdesk::Attachment.s3_path(attachment.id, attachment.content_file_name)
      CloudAdapter::Storage.store(s3_path, File.read(file_path), S3_CONFIG[:bucket], {:acl => 'private', 'content_type' => attachment.content_content_type })
      attachment.canonical_url + '?download=true'
    end

    def attachment_attributes(file_path)
      filename = file_path.split('/').last
      {
        content_file_name: filename,
        content_content_type: 'application/x-yaml',
        content_file_size:  File.size(file_path),
        attachable_id: @workspace.display_id,
        description: 'download_master_template',
        attachable_type: 'MultiLingual::MasterDownload'
      }
    end

    def deliver_email(s3_url)
      MultiLingualMailer.send_mail({user: current_user,
        url: s3_url,
        language: Language.by_code(@language_code)&.name || Language.current.name,
        type: :download
      }).deliver_custom
    end

    def master_download?
      DOWNLOAD_TYPE_BY_ID[@download_type].eql?(:master_download)
    end
  end
end
