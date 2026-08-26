class Itil::Attachment < Helpdesk::Attachment
  self.table_name = :itil_attachments
  
  CUSTOM_TRANSLATIONS = "CustomTranslations".freeze

  has_attached_file :content, 
    :storage => :s3,
    :bucket => S3_CONFIG[:itil_bucket],
    :path => ":reverse_id/:style/:filename",
    :url => "/:s3_alias_url",
    :s3_protocol => :https,
    :s3_host_alias => S3_CONFIG[:itil_bucket],
    :s3_host_name => S3_CONFIG[:s3_host_name],
    s3_permissions: 'private'.freeze,
    :s3_options => {
      :http_open_timeout => S3_CONFIG[:http_open_timeout],
      retry_limit: S3_CONFIG[:max_retries],
      region: S3_CONFIG[:region],
      :http_read_timeout => S3_CONFIG[:http_read_timeout]
    },
    :s3_server_side_encryption => 'AES256',
    :whiny => false,
    validate_media_type: false,
    :styles => Proc.new  { |attachment| attachment.instance.attachment_sizes }

  # Rails3 - before_post_process callbacks are not carried on to child-classes. 
  # Needs to be manually updated.
  before_post_process :image?, :valid_image?

  before_validation :size_limit_for_translations
  HALF_MB = 512 * 1024

  scope :custom_translations, -> {
    where(attachable_type: CUSTOM_TRANSLATIONS)
  }

  before_update :reprocess_attachment, if: :can_reprocess?

# Refer - https://github.com/thoughtbot/paperclip/issues/274
# https://github.com/thoughtbot/paperclip/wiki/Interpolations
  Paperclip.interpolates(:reverse_id) do |attachment, style|
    if  Account.current.is_sandbox? && (( Account.current.catalog_item_icon_sb? && attachment.instance.attachable_type.eql?("Catalog::Item") ) || ( attachment.instance.attachable_type.eql?('DocumentTemplate')))
      "sandbox/#{attachment.instance.id.to_s.reverse}"
    else
      attachment.instance.id.to_s.reverse
    end
  end

  include ::InstanceManagementConcerns::SandboxConcern

  handle_sandbox_operation parent_column: :attachable_id

  # default scope from belongs_to_account adds condition as helpdesk_attachments.account_id
  # overriding default scope for itil_attachment here.
  def self.default_scope
    where(account_id: Account.current.id) if Account.current
  end

  def self.translation_for(locale)
    custom_translations.find_by(description: locale)
  end

  def sandbox_create_filter_columns
    %w(id account_id created_at updated_at)
  end

  def reverse_attachment_id
    self.id.to_s.reverse
  end

  # method used in sandbox starts here
  def diff_allowed
   ( Account.current.catalog_item_icon_sb? && attachable_type.eql?("Catalog::Item") ) || ( attachable_type.eql?('DocumentTemplate') )
  end

  def content_types
    content.styles.keys << :original
  end

  def source_path_sandbox(content_type = content_types.first)
    return "sandbox/#{content.path(content_type)}" unless Account.current.is_sandbox?
    _dirname, _slash, basename = content.path(content_type).partition("/")
    basename
  end

  def reprocess_attachment
    copy_attachment_to_s3_sandbox
    prefix = id.to_s.reverse
    object = CloudAdapter::Storage.find_with_prefix(prefix, S3_CONFIG[:itil_bucket])
    object.each do |attachment|
      attachment.delete if attachment.key.include?(content_file_name)
    end
  end

  # this method is used in post migration helper to copy catlog icon during sandbox creation
  # In case of sandbox creation source path is nil
  # In case of sync source path is provided
  def copy_attachment_to_s3_sandbox(source_paths = nil)
    write_options = { server_side_encryption: "AES256", acl: "private" }
    content_types.each do |content_type|
      begin
        source_path = (source_paths.present? && source_paths[content_type].present?) ? source_paths[content_type] : source_path_sandbox(content_type)
        Rails.logger.info "SANDBOX_ERROR ICON_MISSING_IN_S3::: #{s3_obj}, content_type: #{content_type}" and next unless CloudAdapter::Storage.exists?(source_path, content.bucket_name, write_options)
        s3_obj = CloudAdapter::Storage.read(source_path, S3_CONFIG[:itil_bucket], write_options)
        CloudAdapter::Storage.store(content.path(content_type), s3_obj, content.bucket_name, write_options)
      rescue => e
        Rails.logger.info "SANDBOX_ERROR Error while copying icon:: #{e.message}"
      end
    end
  end
  # method used in sandbox end here

  def authenticated_s3_get_url(options={})
    options.reverse_merge! :expires_in => 2.minutes.to_i, :secure => true
    options.merge!(CONTENT_DISPOSITION_OPTION) if force_download?(self)
    CloudAdapter::Storage.url_for content.path, content.bucket_name , options
  end

  def attachment_path
    Rails.application.routes.url_helpers.itil_attachment_path(self)
  end

  def canonical_url
    Rails.application.routes.url_helpers.itil_attachment_url(self, host: account.full_domain,
                                                                 protocol: account.main_url_protocol)
  end

  def content_file_size_in_kb
    (content_file_size / 1024.0).round(2)
  end

  def parent_module
    attachable_type.underscore
  end

  def can_reprocess?
    Account.current.is_sandbox? && attachable_type.eql?('DocumentTemplate')
  end

  private

  def is_custom_translation?
    self.attachable_type.eql?(CUSTOM_TRANSLATIONS)
  end

  def size_limit_for_translations
    if is_custom_translation? && content.size > HALF_MB
      self.errors.add(:base, I18n.t('js_translations.custom_translation.size_error'))
    end
  end
end
