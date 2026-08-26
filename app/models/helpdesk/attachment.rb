# encoding: utf-8
require 'mime/types'

class Helpdesk::Attachment < ApplicationRecord

  include Helpdesk::Utils::Attachment
  include Helpdesk::AttachmentDownload::Util
  include ::UtilityConcerns::CentralService

  self.primary_key = :id

  attr_reader :check_inline_image
  attr_accessor :skip_virus_detection, :bulk_purge
  attr_accessor :skip_file_type_validation
  attr_reader :content_remote_url

  BINARY_TYPE = "application/octet-stream"

  PLAIN_TEXT_WITH_UTF8_ENCODING = 'text/plain;charset=utf-8'.freeze

  MAX_DIMENSIONS = 16000000

  #Below are list of control characters. Please refer https://en.m.wikipedia.org/wiki/Unicode_control_characters
  CONTROL_CHARACTER_PATTERN = /[\u0000-\u001f]|\u007f|[\u0080-\u009f]|[\u202a-\u202e]/

  STANDALONE_ATTACHMENT_TYPE = 'UserDraft'.freeze

  REQUESTED_DOCUMENT_ATTACHEMENT_TYPE = 'Catalog::RequestedDocument'.freeze

  DOCUMENT_TEMPLATE_ATTACHMENT_TYPE = 'DocumentTemplate'.freeze

  SHARED_ATTACHMENT_TYPE = %w(Account Itil::FormTemplate).freeze

  ACTIVITY_ATTACHABLE_TYPE = %w(Helpdesk::Ticket Catalog::RequestedItem).freeze

  SUPPORTED_MODULES_FOR_ACTIVITY = [TicketConstants::HELPDESK_TICKET_MODEL, TicketConstants::REQUESTED_ITEM_MODEL, Itil::ChangeConstants::ITIL_CHANGE_MODEL, Itil::ProblemConstants::PROBLEM_MODEL].freeze
  SUPPORTED_CENTRAL_PUSH_MODELS = TicketConstants::TICKET_MODELS + [Itil::ChangeConstants::ITIL_CHANGE_MODEL, Itil::ProblemConstants::PROBLEM_MODEL].freeze

  self.table_name =  "helpdesk_attachments"
  
  belongs_to_account

  belongs_to :user, class_name: "User", foreign_key: "uploaded_by", inverse_of: :attachments
  has_one :attachment_mapping, dependent: :destroy, inverse_of: :attachment
  belongs_to :attachable, polymorphic: true, autosave: false

  has_many :shared_attachments, :class_name => 'Helpdesk::SharedAttachment'
  before_save :sanitise_file_name, if: :content_file_name

  # [GENERAL] - sdk1 deprecated error from paperclip.
    has_attached_file :content,
    :storage => :s3,
    bucket: S3_CONFIG[:bucket],
    :path => "data/helpdesk/attachments/#{Rails.env}/:id/:style/:filename",
    :s3_protocol => :https,
    :url => "/:s3_alias_url",
    :s3_host_alias => S3_CONFIG[:bucket_name],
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

  # TODO - please remove this. Refer https://github.com/thoughtbot/paperclip#security-validations
    do_not_validate_attachment_file_type :content

    # validate :content_type_validation

    validate :attachment_extensions, on: :create, if: -> { Account.current.whitelisted_attachment_extensions? }

    validate :validate_content_updated_at, on: :create, if: -> { content_updated_at.present? }

    validate :validate_content_file_size, on: :create, if: -> { content_file_size.present? }

    scope :gallery_images, -> {
      where(description: 'public',attachable_type: 'Image Upload').order("created_at DESC").limit(20)
    }

    scope :standalone, -> { where(attachable_type: STANDALONE_ATTACHMENT_TYPE) }

    scope :requested_document, -> { where(attachable_type: REQUESTED_DOCUMENT_ATTACHEMENT_TYPE) }

    scope :document_template, -> { where(attachable_type: DOCUMENT_TEMPLATE_ATTACHMENT_TYPE) }

    scope :shared, -> { where(attachable_type: SHARED_ATTACHMENT_TYPE) }

    central_publishable blueprint: Helpdesk::AttachmentBlueprint, on: [:update, :destroy]
    # Rails3 - before_post_process callbacks are not carried on to child-classes. 
    # changes made to this line needs to be duplicated in itil/attachment too.
    before_post_process :image?, :valid_image?
    before_save :set_account_id
    before_save :set_user_id, if: -> { self.class.eql?(Helpdesk::Attachment) }
    after_commit :create_attachment_mapping, on: [:create, :update], if: -> {
      attachable_id.present?
    }

    after_validation :set_content_type, if: :content_file_name, on: :create
    after_validation :virus_in_attachment?, on: :create

    # When we are validating content type this should be in place
    # def content_type_validation
    #   options = {content_type: ATTACHMENT_WHITELIST.values, attributes: :content }
    #   @validator = Paperclip::Validators::AttachmentContentTypeValidator.new(options)
    #   @validator.validate(self)
    # end

  class << self

    def s3_path(att_id, content_file_name)
      "data/helpdesk/attachments/#{Rails.env}/#{att_id}/original/#{content_file_name}"
    end

    def create_for_3rd_party account, item, attached, i, content_id
      unless item.validate_attachment_size({:content => attached.tempfile}) || validate_attachment_extension_from_email({content: attached})
        filename = self.new.utf8_name attached.original_filename,
                             "attachment-#{i+1}"
        attributes = { :content_file_name => filename,
                       :content_content_type => attached.content_type,
                       :content_file_size => attached.tempfile.size.to_i
                      }
        write_options = { :content_type => attached.content_type }
        if attached.content_type.include?("image") && content_id
          model = item.is_a?(Helpdesk::Ticket) ? "Ticket" : "Note"
          attributes.merge!({:description => "content_id", :attachable_type => "#{model}::Inline"})
          write_options.merge!({:acl => "private"})     
        end

        att = account.attachments.new(attributes)
        att.skip_virus_detection = true
        if att.save
          path = s3_path(att.id, att.content_file_name)
          CloudAdapter::Storage.store(path,
                                     attached.tempfile, 
                                     S3_CONFIG[:bucket], 
                                     write_options)
          att
        end
      end
    end

    # Used for processing attachments from emails via webhooks @ EmailServiceController#create
    # this method is also used in workflow for copying ticket attachments to notes.
    def copy_attachment_to_s3(att_id, att_file_name, source_bucket, source_path)
      source_path = CGI.escape(source_path)
      s3_obj = CloudAdapter::Storage.get_object(s3_path(att_id, att_file_name), S3_CONFIG[:bucket])
      write_options = { server_side_encryption: "AES256", acl: "private" }
      CloudAdapter::Storage.copy(s3_obj, source_bucket, source_path, write_options)
    end

    def create_attachment_from_email_params(account, item, options = {}, inline = false)
      return if options.blank? || item.validate_attachment_size({size_in_bytes: options["size_in_bytes"]}) || validate_attachment_extension_from_email({file_name: options["filename"]})
      attributes = { content_file_name: options["filename"], content_content_type: options["type"], content_file_size: options["size_in_bytes"] }
      # sample s3_location => s3://<bucket-name>/<var_name>/<var_name>/<message-id>/<uuid>
      arr = options["location"].split('//')[1].split('/', 2)
      source_bucket = arr[0]
      source_key = arr[1]
      if attributes[:content_content_type].include?("image") && inline
        attributes[:description] = "content_id"
        if item.is_a?(Helpdesk::Ticket)
          attributes[:attachable_type] = "Ticket::Inline"
        elsif item.is_a?(Helpdesk::Note)
          attributes[:attachable_type] = "Note::Inline"
        elsif item.is_a?(Solution::Article)
          attributes[:attachable_type] = "Image Upload"
        end   
      end
      att = account.attachments.new(attributes)
      att.skip_virus_detection = true
      if att.save
        copy_attachment_to_s3(att.id, att.content_file_name, source_bucket, source_key)
        att
      end
    end

    def decode_token token, account = Account.current
      JWT.decode(token, account.attachment_secret).first.with_indifferent_access
    end

    # validating attachments extensions from email explicitly to throw exception and add note to the ticket
    def validate_attachment_extension_from_email(args)
      return unless Account.current.whitelisted_attachment_extensions?
      allowed_extensions = Account.current.whitelisted_attachment_extensions
      file_name = args[:file_name] || args[:content]&.original_filename
      ext = File.extname(file_name.to_s).downcase
      return if allowed_extensions.blank? || (ext.empty? && Account.current.allow_empty_extension?) || allowed_extensions.include?(ext)
      raise Helpdesk::Utils::Attachment::ExtensionError, "Invalid attachment extension - #{file_name}"
    end
  end
  # Itil related method resource
  def resource
    url = self.authenticated_s3_get_url
    io  = URI.open(url)
    if io
      def io.original_filename; base_uri.path.split('/').last.gsub("%20"," "); end
    end
    io
  end

  def standalone?
    attachable_type.eql?(STANDALONE_ATTACHMENT_TYPE)
  end

  def s3_permissions
    public_permissions? ? "public-read" : "private"
  end

  def public_permissions?
    description and (description == "logo" || description == "fav_icon" || description == "public" || description == "content_id")
  end

  def set_content_type
    file_ext = file_extension_type
    self.content_content_type = BINARY_TYPE if !ATTACHMENT_WHITELIST.key?(file_ext) || (ATTACHMENT_WHITELIST[file_ext] != self[:content_content_type].downcase)
  end

  # redefining this method to set utf-8 encoded content type for .txt files.
  def content_content_type
    (Account.current.utf8_encoding_for_text_files? && file_extension_type && file_extension_type.include?('txt')) ? PLAIN_TEXT_WITH_UTF8_ENCODING : self[:content_content_type]
  end

  def file_extension_type
    File.extname(content_file_name.to_s).gsub('.', '').downcase
  end

  def attachment_url
    class_string =  self.class
    "#{class_string.to_s.tableize}/#{id}/#{content_file_name}"
  end

  def attachment_path
    Rails.application.routes.url_helpers.helpdesk_attachment_path(self)
  end

  def canonical_url
    return nil if inactive_generated_doc?
    Rails.application.routes.url_helpers.helpdesk_attachment_url(self, host: account.full_domain, 
      protocol: account.main_url_protocol)
  end

  def authenticated_s3_get_url(options={})
    options.reverse_merge! :expires_in => 2.minutes.to_i, :secure => true
    options.merge!(CONTENT_DISPOSITION_OPTION) if force_download?(self)
    CloudAdapter::Storage.url_for content.path, content.bucket_name , options
  end

  def authenticated_s3_iam_user_get_url(options = {})
    # Since from inline attachment get url we are calling authenticated_s3_get_url, IMDS access is high since that uses role credentials.
    # because of that throttling is happening and requests are spending time is generating presigned url till the retry gets completed during throttling.
    # To avoid that throttling and increased response time, changing those calls to use IAM user credentials to generate presigned URL
    # We can remove this once we migrated all accounts to use CDN based presigned url
    options.reverse_merge!(expires_in: 2.minutes.to_i, secure: true)
    CloudAdapter::Storage.url_for(content.path, content.bucket_name, options)
  end

  def image?
    return @check_inline_image = true if RequestStore.store[:force_icon_image] && content_file_size < 5242880 && content_content_type.eql?('binary/octet-stream')
    @check_inline_image = ((!(content_content_type =~ /^image.*/).nil?) and (content_file_size < 5242880))
  end

  def audio?(content_type = /^audio.*/)
     (!(content_content_type =~ content_type).nil?) and (content_file_size < 5242880)
  end

  def mp3?
    audio? /^audio\/(mp3|mpeg)/
  end

  def attachment_sizes
    return {logo: "x100>"} if description == "logo" || description == "workspace_logo"
    return {:fav_icon  => "32x32>" } if self.description == "fav_icon"
    return {medium: "260x260>"} if self.attachable_type == "Catalog::Item"
    return {:medium => "260x260>",:thumb  => "60x60#" } if self.attachable_type == "User"
    return {}
  end

  def exclude
    [:account_id, :description, :content_updated_at, :attachable_id, :attachable_type]
  end

  def attachment_url_for_api(secure = true, expires_in: 1.day.to_i)
    return nil if inactive_generated_doc?
    # Since url_for method doesn't set the expiry correctly, we are using iam_user_url
    options = { expires_in: expires_in, secure: secure, response_content_type: content.content_type }
    options.merge!(CONTENT_DISPOSITION_OPTION) if force_download?(self)
    CloudAdapter::Storage.url_for(content.path, content.bucket_name, options)
  end


  def as_json(options = {})
    return super(options) unless options[:tailored_json].blank?
    options[:except] = exclude
    options[:methods] = [:attachment_url_for_api]
    json_hash = super(options)
    #json_hash[:attachment_url] = json_hash['attachment'].delete(:attachment_url_for_api)
    attachment_hash = json_hash['attachment']
    attachment_hash[:attachment_url] = attachment_hash.delete(:attachment_url_for_api)
    json_hash['attachment'] = attachment_hash
  end

  def to_xml(options = {})
     options[:indent] ||= 2
     attachment_expiry = Current::AttachmentUrlExtension.url_extension_enabled? ? 1.week : 1.day
      xml = options[:builder] ||= ::Builder::XmlMarkup.new(:indent => options[:indent])
      xml.instruct! unless options[:skip_instruct]
      super(:builder => xml, :skip_instruct => true,:except => exclude) do |xml|
         xml.tag!('attachment_url', attachment_url_for_api(true, expires_in: attachment_expiry.to_i))
     end
   end

  def expiring_url(style = "original",expiry = 300)
    CloudAdapter::Storage.url_for(content.path(style.to_sym), content.bucket_name,
                                          :expires_in => expiry.to_i,
                                          :secure => true)
  end

  def to_liquid
    @helpdesk_attachment_drop ||= Helpdesk::AttachmentDrop.new self
  end

  def valid_image?
    begin
      file_path = content.queued_for_write[:original].path
      dimensions = Paperclip::Geometry.from_file(file_path)
      # errors.add('Dimensions are higher than Expected.') unless ((dimensions.width * dimensions.height) <= MAX_DIMENSIONS)
      pixel_size = dimensions.width * dimensions.height
      @check_inline_image = (pixel_size <= MAX_DIMENSIONS && (content_content_type == 'image/gif' ? ((content_file_size / pixel_size) < 1000) : true ))
    rescue Exception => e
      NewRelic::Agent.notice_error(e,{:description => "Error occoured in Validating Images."})
      @check_inline_image = false
    end
  end

  def inline_url 
    "#{AppConfig[:attachment][Rails.env][:protocol]}://#{AppConfig[:attachment][Rails.env][:domain][PodConfig['CURRENT_POD']]}#{AppConfig[:attachment][Rails.env][:port]}#{inline_url_path}"    
  end

  def inline_url_path
    "/inline/attachment?token=#{self.encoded_token}"
  end

  def store_type
    AppConfig[:attachment][:category][self.class.name.dup.gsub!("::","").underscore]
  end

  def encoded_token
    JWT.encode({ :id => self.id, :domain => Account.current.full_domain, :type => self.store_type }, Account.current.attachment_secret)
  end

  def image_tag_contents
    "#{self.inline_url}\" class=\"inline-image\" data-id = \"#{self.id}\" data-store-type = \"#{self.store_type}\""
  end

  # def inline_image?
  #   self.attachable_type.include?("Inline") || self.attachable_type.include?("Image Upload")
  # end

  def get_attachment_name
    content_file_name
  end

  def pdf?
    content_content_type.include?('application/pdf')
  end

  def doc_generator_attachment?
    if Account.current&.esm_doc_list_view_m1?
      (attachable_type.eql?('Catalog::RequestedDocument') && attachable.status_completed?) ||
        (attachable_type.eql?('Helpdesk::Note') && attachable.document?)
    else
      attachable_type.eql?('Helpdesk::Note') && attachable.document?
    end
  end

  def inactive_generated_doc?
    return false unless doc_generator_attachment?
    if attachable_type.eql?('Catalog::RequestedDocument')
      !attachable&.active
    else
      !attachable.requested_document&.active
    end
  end

  def requested_document_restricted?
    if attachable_type.eql?('Catalog::RequestedDocument')
      requested_document = attachable
    else
      requested_document = attachable.requested_document
    end
    requested_document&.restricted || false
  end

  def doc_requested_for_current_user?
    if attachable_type.eql?('Catalog::RequestedDocument')
      attachable.user_id == User.current.id
    else
      attachable.requested_document&.user_id == User.current.id
    end
  end

  def accessible?
    return true if Account.current.old_sandbox?
    return true unless doc_generator_attachment?
    return true unless User.current # for the case of generating central payload through worker, user context will be unavailable
    return true if doc_requested_for_current_user?
    if Account.current.esm_doc_list_view_m1?
      privilege = requested_document_restricted? ? :view_requested_document_restricted : :view_requested_document
      privilege_obj = (attachable_type.eql?('Catalog::RequestedDocument') && attachable.status_completed?) ? attachable : attachable.notable
    else
      privilege = requested_document_restricted? ? :generate_view_restricted_docs : :generate_view_docs
      privilege_obj = attachable.notable
    end
    User.current.privilege?(privilege, privilege_obj, options: { workspace_id: privilege_obj.try(:workspace_id) })
  end

  def accessible_in_portal?
    return true if Account.current.old_sandbox?
    !doc_generator_attachment? || !requested_document_restricted? || doc_requested_for_current_user?
  end

  def content_remote_url=(url)
    self.content = Paperclip.io_adapters.for(URI.parse(url).to_s, { hash_digest: Digest::MD5 })
    @content_remote_url = url
  end

  def attachable_ticket
    case attachable_type
    when 'Helpdesk::Note'         then attachable.notable
    when 'Helpdesk::Ticket'       then attachable
    when 'Catalog::RequestedItem' then attachable.service_request
    when 'Catalog::RequestedDocument' then attachable.requested_item.service_request
    end
  end

  def create_attachment_mapping
    return if attachable_ticket.blank? || !attachable_ticket.service_request?
    return if should_skip_requested_document_mapping?
    mapping = build_attachment_mapping(ticket_id: attachable_ticket.id, account_id: Account.current.id)
    mapping.save!
  end

  def should_skip_requested_document_mapping?
    return false unless attachable_type.eql?('Catalog::RequestedDocument')
    !attachable.status_completed?
  end

  def delete_attachment_mapping
    attachment_mapping&.destroy
  end

  def presigned_upload_url(expires_in: 300)
    bucket = content.bucket_name # or S3_CONFIG[:bucket] if you want to use config directly
    CloudAdapter::Storage.url_for(content.path, bucket, expires_in: expires_in, action: :put)
  end

  private

  def set_user_id
    self.uploaded_by = User.current&.id || Account.current.system_user_from_cache.id
  end

  def collect_model_changes
      @collected_model_changes ||= (
        begin
          super()
          attachments_payload = {
            association_action => {
              id: id,
              name: file_name
            }
          }
          # Field attachment: include field_label so activity can show "removed ... from Attach_One"
          if parent_type.present? && attachable&.respond_to?(:item)
            field_label = attachable.item.flat_fields.find { |f| f.column_name.to_s == parent_type.to_s }&.label
            attachments_payload[:field_label] = field_label if field_label.present?
          end
          @central_changes.merge!({
            attachment: {
              attachments: attachments_payload
            }
          })
        rescue => e
          NewRelic::Agent.notice_error(e)
          @central_changes = nil
        end
      true
    )
  end

  def central_v2_target
    attachable.central_v2_target
  end

  def central_v2_operation
    :update
  end

  def push_to_central_v2?
    return false if (TicketConstants::TICKET_MODELS.include?(attachable_type) || TicketConstants::REQUESTED_ITEM_MODEL == attachable_type) && (destroyed_by_association || bulk_purge)
    # Field attachments: allow push only on destroy; add is pushed via RequestedItem when associate populates the hash
    return transaction_include_any_action?([:destroy]) if TicketConstants::REQUESTED_ITEM_MODEL == attachable_type && parent_type.present?
    SUPPORTED_MODULES_FOR_ACTIVITY.include?(attachable_type) || attachable_with_parent?
  end

  def get_options
    SUPPORTED_CENTRAL_PUSH_MODELS.include?(attachable_type) ? { payload_type: "#{central_v2_target}_#{central_v2_operation}".to_sym } : {}
  end

  def push_to_central_v2
    collect_model_changes
    params = attachable_with_parent? ? attachable.parent.collect_properties_v2 : attachable.collect_properties_v2(get_options)
    params[:central_changes][:model_changes] = @central_changes[:attachment]
    super(params)
  end

  def attachable_with_parent?
    @attachable_with_parent ||= Itil::ApiItilConstants::ITIL_PLANNING_FIELDS.include?(attachable_type) && attachable.respond_to?(:parent)
  end

  def association_action
    @association_action ||= (transaction_include_any_action?([:destroy]) ? :removed : :added)
  end

  def file_name
    destroyed? ? content_file_name_was : content_file_name
  end

  def sanitise_file_name
    self.content_file_name.gsub!(CONTROL_CHARACTER_PATTERN,'')
  end

  def set_random_secret
    self.random_secret = SecureRandom.hex(8)
  end

  def set_account_id
    unless self.account_id
      if attachable and self.attachable.class.name=="Account"
        self.account_id = self.attachable_id
      elsif attachable
        self.account_id = attachable.account_id
      end
    end
  end

  def virus_in_attachment?
    errors.add(:base, I18n.t('multifile_attachments.virus_found_warning')) if attachment_has_virus?
  end

  def attachment_extensions
    errors.add(:base, I18n.t('multifile_attachments.invalid_attachment_extension')) unless valid_attachment_extension?
  end

  def validate_content_updated_at
    errors.add(:content_updated_at, message: :invalid) unless valid_int?(content_updated_at.to_i)
  end

  def validate_content_file_size
    errors.add(:content_file_size, message: :invalid) unless valid_bigint?(content_file_size.to_i)
  end

  def valid_int?(value)
    value >= 0 && value < 2**31 # Integer Limit (4)
  end

  def valid_bigint?(value)
    value >= 0 && value < 2**63 # Integer Limit (8)
  end
end
