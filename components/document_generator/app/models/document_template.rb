# frozen_string_literal: false

class DocumentTemplate < ApplicationRecord
  include DocTemplate::Constants
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService
  include DocumentTemplate::CentralV2Methods

  PDF_ATTACHMENT_DESC = 'pdf_attachment'.freeze

  attr_accessor :mark_service_items_as_draft, :form_params, :form_fields_before, :form_fields_after

  handle_sandbox_operation

  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }
  central_publishable central_target: :document_template, blueprint: DocumentGenerator::TemplateBlueprint

  self.table_name = 'document_templates'
  self.primary_key = :id

  enum state: { active: 1, inactive: 0 }
  alias_attribute :title, :name
  belongs_to_account

  handle_record_not_unique(index: 'index_doc_templates_on_acc_and_ws_and_name', message: { value: I18n.t('admin.workflow.name_taken') })
  xss_sanitize only:[:name, :description], plain_sanitizer: [:name, :description]
  belongs_to :workspace, class_name: 'Workspace', primary_key: :display_id
  has_one :attachment, -> { where(attachment_data: nil) }, as: :attachable, class_name: 'Itil::Attachment', dependent: :destroy
  has_one :pdf_attachment, -> { where(attachment_data: PDF_ATTACHMENT_DESC) }, as: :attachable, class_name: 'Itil::Attachment', dependent: :destroy
  has_one :form, inverse_of: :template, foreign_key: :template_id, class_name: 'DocumentTemplateForm', dependent: :destroy
  has_many :catalog_items, class_name: 'Catalog::Item', inverse_of: :document_template, foreign_key: :template_id

  default_scope { order(state: :desc, name:  :asc) }
  scope :active, -> { where(state: TEMPLATE_STATE[:active]) }
  scope :deleted, -> { where(deleted: true) }
  scope :not_deleted, -> { where(deleted: false) }
  accepts_nested_attributes_for :attachment
  accepts_nested_attributes_for :pdf_attachment
  store_accessor :configs, :signature_info, :placeholders, :page_layout, :coordinate_system, :delete_documents_on_ticket_delete
  before_save :nullify_storage_config, if: -> { storage_app_id.blank? }
  before_validation :sanitize_storage_path
  validate :validate_storage_configuration
  after_commit -> { remove_association_from_items }, on: :destroy
  after_commit -> { remove_association_from_items }, on: :update, if: -> { new_state_is_inactive? || soft_deleted? }
  after_commit :update_service_items, on: :update, unless: -> { soft_deleted? }
  before_save :capture_form_fields_before, if: -> { form_params.present? && Account.current.esm_doc_list_view? }
  after_commit :resync_requested_documents, on: :update, if: -> { should_resync_requested_documents? }
  after_commit -> { DocumentGenerator::FormHelper.sync_default_form(self) }, if: -> { form_params.blank? && Account.current.esm_template_form_seeding? && placeholders_changed? }
  before_update :update_name_on_archive, if: -> { Account.current.esm_doc_list_view? && deleted_changed? && deleted }
  after_save :process_form_fields, if: -> { form_params.present? }

  def resolved_esign_app_id
    esign_app_id || workspace.esign_app_id
  end

  def collect_model_changes
    super
    @central_changes.merge!(collect_config_changes)
    @central_changes.merge!(collect_attachment_changes)
    @central_changes.merge!(esign_provider_changes)
    @central_changes.merge!(storage_provider_changes)
    @central_changes.delete(:configs) if @central_changes[:configs].blank?
  end

  def esign_provider_changes
    return {} unless esign_app_id_previously_changed?
    {
      esign_app_name: [
        esign_app_name(esign_app_id_previously_was),
        esign_app_name(esign_app_id)
      ]
    }
  end

  def esign_app_name(app_id = esign_app_id)
    ESIGN_PROVIDER[app_id]
  end

  def storage_provider_changes
    return {} unless storage_app_id_previously_changed?
    {
      storage_app_name: [
        storage_app_name(storage_app_id_previously_was),
        storage_app_name(storage_app_id)
      ]
    }
  end

  def storage_app_name(app_id = storage_app_id)
    MarketplaceConfig::MKP_EXTENSION_IDS.invert[app_id]
  end

  def collect_attachment_changes
    return {} unless attachment.saved_change_to_attachable_type?
    { attachment: { name: [nil, attachment.content_file_name] } }
  end


  def configs
    val = read_attribute(:configs)
    val.is_a?(String) ? JSON.parse(val) : val
  end

  def esign_template?
    signature_info.present?
  end

  def pdf_attachment=(attachment)
    attachment.attachment_data = PDF_ATTACHMENT_DESC
    super(attachment)
  end

  def placeholders
    super || []
  end

  def signature_info
    super || []
  end

  def page_layout
    super || {}
  end

  def coordinate_system
    super || {}
  end

  def page_dimensions
    page_layout['page_dimensions'] || {}
  end

  def page_dimension(page_number)
    page_dimensions[page_number.to_s]
  end

  def extract_and_store_page_dimensions_from_pdf(pdf_attachment)
    return false if pdf_attachment.blank?

    page_layout_data = DocumentGenerator::Services::PdfPageDimensionExtractor.extract_from_attachment(pdf_attachment)
    if page_layout_data.present?
      apply_extracted_page_layout(page_layout_data)
    else
      Rails.logger.warn("template #{id || 'new'} no data")
      false
    end
  rescue => e
    Result::ErrorHandler.call(e, silent: true, context: "PAGE_DIMENSION_EXTRACTION template_id:#{id || 'new'}")
    false
  end

  def mandatory_placeholders(item = nil)
    return [] if placeholders.blank?

    Account.current&.esm_doc_list_view? ? mandatory_placeholders_from_form : mandatory_placeholders_from_item(item)
  end

  def mandatory_placeholders_from_form
    return [] if form.blank?

    form.fields.filter_map do |field|
      field.name if field.required && placeholders.include?("{{#{field.label}}}")
    end
  end

  def mandatory_placeholders_from_item(item)
    return [] if item.blank?

    placeholders.select { |placeholder| placeholder_mandatory?(placeholder, item) }
  end

  def placeholder_mandatory?(placeholder, item)
    return false if placeholder.blank?
    return false if item.blank?

    mapping = item.placeholder_mappings[placeholder]
    mapping.blank? || mapping[1]
  end

  def native_provider?
    resolved_esign_app_id.eql?(NATIVE_APP_ID)
  end

  def placeholders_changed?
    previous_placeholders = configs_previously_was.try(:[], 'placeholders') || []
    previous_placeholders != placeholders
  end

  def signature_info_changed?
    previous_signature_info = configs_previously_was&.dig('signature_info') || []
    previous_signature_info != signature_info
  end

  def new_state_is_inactive?
    state_previously_changed? && state == 'inactive'
  end

  def soft_deleted?
    deleted_previously_changed? && deleted == true
  end

  private

  def apply_extracted_page_layout(page_layout_data)
    self.page_layout = page_layout_data
    self.coordinate_system = DEFAULT_COORDINATE_SYSTEM
    true
  end

  def nullify_storage_config
    self.storage_config = nil
  end

  def update_name_on_archive
    self.name = "#{name[0...230]}_#{id}"
    self.api_name = nil
  end

  def sanitize_storage_path
    return unless storage_fields_changed?
    return if storage_app_id.blank? || storage_config.blank? || storage_config['storage_path'].blank?
    validator = DocumentGenerator::StoragePathValidator.new
    sanitized_path = validator.sanitize_storage_path(storage_config['storage_path'])
    storage_config['storage_path'] = sanitized_path
  end

  def validate_storage_configuration
    return unless storage_fields_changed?
    return if storage_app_id.blank?
    if storage_config.blank? || storage_config['storage_path'].blank?
      errors.add(:storage_path, I18n.t('js_translations.document_template.storage_path_required'))
      return
    end

    validate_storage_path(storage_config['storage_path'])
  end

  def validate_storage_path(storage_path)
    validator = DocumentGenerator::StoragePathValidator.new
    result = validator.validate_storage_path(storage_path)
    return if result.success?
    result.errors.each do |error|
      handle_storage_path_validation_error(error)
    end
  end

  def handle_storage_path_validation_error(error)
    case error.code
    when :storage_path_blank
      errors.add(:storage_path, I18n.t('js_translations.document_template.storage_path_required'))
    when :storage_path_restricted_characters
      errors.add(:storage_path, I18n.t('js_translations.document_template.invalid_storage_path_error', characters: error.details))
    when :unsupported_placeholders
      errors.add(:storage_path, I18n.t('js_translations.document_template.unsupported_placeholders'))
    else
      errors.add(:storage_path, error.details)
    end
    return
  end

  def storage_fields_changed?
    return true if new_record?
    return true if storage_app_id_changed?
    return true if storage_config_changed?
    false
  end

  def remove_association_from_items
    return unless catalog_items.exists?

    SidekiqWorker.enqueue(DocumentGenerator::UpdateServiceItems, template_id: id, action: :destroy)
  end

  def update_service_items
    return unless catalog_items.exists?

    SidekiqWorker.enqueue(DocumentGenerator::UpdateServiceItems, template_id: id, action: :update, mark_as_draft: mark_service_items_as_draft)
  end

  def should_resync_requested_documents?
    name_previously_changed? && Account.current.esm_doc_list_view?
  end

  def resync_requested_documents
    DocumentGenerator::Services::RequestedDocumentResync.new(
      account_id: account_id,
      where_conditions: { template_id: id },
      field_name: :document_template_name,
      old_value: name_previously_was,
      new_value: name,
      error_context: 'DocumentTemplate'
    ).call
  end

  def process_form_fields
    result = DocumentGenerator::Services::FormBuilderService.call(
      template: self,
      form_params: form_params
    )

    if result.success?
      merge_form_fields_changes if Account.current.esm_doc_list_view?
      return
    end

    errors.add(:form, :invalid)
    raise ActiveRecord::RecordInvalid, self
  end
end
