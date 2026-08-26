# frozen_string_literal: true
module Catalog
  class RequestedDocument < ApplicationRecord
    include ::LookupFields::HandlerMethods
    include ::DocumentGenerator::Constants
    include ::UtilityConcerns::CentralService
    include ::DocumentGenerator::StorageUtils
    include ::Catalog::RequestedDocument::CentralV2Methods

    self.table_name = 'catalog_requested_documents'
    self.primary_key = :id

    attr_accessor :skip_rts_event, :skip_note_deletion

    has_fields class_name: 'DocumentTemplateForm',
               flexifield_classes: ['RequestedDocumentValue'],
               form_id: 'template_form_id'

    belongs_to_account
    belongs_to :workspace, primary_key: :display_id
    belongs_to :requested_item, class_name: 'Catalog::RequestedItem', inverse_of: :requested_documents
    belongs_to :note, class_name: 'Helpdesk::Note'
    belongs_to :user, class_name: 'User'
    belongs_to :owner, class_name: 'User', optional: true
    belongs_to :document_template, class_name: 'DocumentTemplate', foreign_key: :template_id
    has_one :direct_attachment, as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy
    has_one :attachment, through: :note, source: :attachments
    alias_method :attachment_through_note, :attachment
    def attachment # TODO: remove during esm_doc_list_view_m1 cleanup and use direct_attachment only
      if Account.current&.esm_doc_list_view_m1?
        direct_attachment
        # change all references of direct_attachment to attachment during cleanup. used for preloading in many places
      else
        attachment_through_note
      end
    end

    has_many :draft_attachments, as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy
    has_many :signature_requests, primary_key: :signature_request_id, foreign_key: :sign_request_id, inverse_of: :requested_document, dependent: :destroy
    has_one :signature_usage, primary_key: :signature_request_id, foreign_key: :sign_request_id, inverse_of: :requested_document
    before_save :mark_old_requested_documents_expired, if: -> { publishing? || (status_changed? && status_signature_awaiting?) }
    before_validation :update_version, on: :create
    scope :active, -> { where(active: true) }
    scope :with_ticket_documents_context, -> {
      joins(requested_item: :ticket)
        .includes(:note, requested_item: { ticket: :notes })
    }
    scope :unpublished_by_status, -> { where.not(status: [:completed]) }
    scope :published_by_status, -> { where(status: [:completed]) }
    scope :unpublished_by_note, -> { where(note_id: nil) }
    scope :published_by_note, -> { where.not(note_id: nil) }
    scope :permissible, lambda { |privilege = :view_requested_document|
      where(status: [:completed]).where(::Workspace::PermissibleQuery::RequestedDocuments.build(User.current, privilege))
    }
    validate :presence_of_required_fields, if: :validate_required_fields?, on: :create
    validate :format_of_custom_fields, if: :validate_format_of_fields?

    def self.unpublished # TODO: remove during esm_doc_list_view_m1 cleanup and use unpublished_by_status only
      if Account.current&.esm_doc_list_view_m1?
        unpublished_by_status
      else
        unpublished_by_note
      end
    end

    def self.published # TODO: remove during esm_doc_list_view_m1 cleanup and use published_by_status only
      if Account.current&.esm_doc_list_view_m1?
        published_by_status
      else
        published_by_note
      end
    end

    store_accessor :meta, :signature_meta, :placeholder_meta, :page_layout, :coordinate_system
    validate :fup_limit_not_exceeded, on: :create
    before_save :set_cancelled_audit, if: -> { status_changed? && status_signature_cancelled? }
    before_save :populate_completion_fields, if: -> { Account.current.esm_doc_list_view_m1? && status_changed? && status_completed? }
    before_save :populate_owner_for_esign, if: -> { Account.current.esm_doc_list_view_m1? && status_changed? && status_signature_awaiting? }
    # TODO: During flag cleanup, change this to call remove_document_attachment_mappings! directly
    after_update :remove_note_attachment_mappings!, if: -> { saved_change_to_active?(from: true, to: false) }
    before_destroy :cleanup_attachments_and_note
    after_destroy_commit :delete_helpdesk_note, if: -> { !Account.current.esm_doc_list_view_m1? }
    after_commit :update_requested_item_stage, on: [:update], if: :saved_change_to_status?
    after_create :update_requested_item_stage
    after_commit :create_document_attachment_mappings, if: -> { Account.current.esm_doc_list_view_m1? && status_previously_changed? && status_completed? }
    after_commit :send_event_to_rts, on: [:create, :update], if: -> { !skip_rts_event && status_previously_changed? }
    before_save :set_storage_app_id, :fail_upload_if_storage_disabled, if: -> { status_changed? && status_completed? }
    central_publishable central_target: :document, blueprint: RequestedDocumentBlueprint

    enum status: {
      default: 0,                               # default status when creating record
      generated: 1,                             # generated document and ready to be sent for signature
      signature_awaiting: 2,                    # sent for signature
      completed: 3,                             # all signs completed
      signature_cancelled: 4,                   # user cancelled the signature request
      signature_declined: 5,                    # one or more signature request is declined
      signature_expired: 6,                     # one or more signature request is expired
      signature_initiation_failed: 7,           # signature request sending has failed
    }, _prefix: true unless defined_enums.key?('status')

    enum storage_status: {
      upload_failed: 0,                    # storage upload failed
      upload_success: 1                    # storage upload successful
    }, _prefix: true unless defined_enums.key?('storage_status')

    MAX_REGENERATE_LIMIT = 50

    STATUS_TO_STAGE = {
      default: :requested,
      signature_awaiting: :requested,
      completed: :fulfilled,
      signature_cancelled: :cancelled,
      signature_declined: :cancelled,
      signature_expired: :cancelled
    }.with_indifferent_access.freeze

    TERMINAL_STATUSES = %w[completed signature_cancelled signature_declined signature_expired].freeze

    def name
      attachment&.content_file_name
    end

    def canonical_url
      attachment&.canonical_url
    end

    def service_request
      requested_item&.ticket
    end

    def send_event_to_rts
      trace_id = "#{DOCUMENT_RTS_EVENT_CONTEXT_TYPE}_#{id}_#{SecureRandom.hex(4)}"
      rts_response = Rts::Sender.new(**rts_payload(trace_id)).call
      if rts_response.success?
        Rails.logger.info({ message: '--- RTS Message Sent Successfully ---', document_id: id, trace_id: trace_id }.to_json)
      else
        Rails.logger.error({ message: '--- RTS Message Sending Failed ---', document_id: id, trace_id: trace_id }.to_json)
      end
    end

    def generated_file_name(generator_type = 'pdf')
      striped_template = document_template.name.tr(' ', '_')[0, 122]
      [striped_template.gsub(%r{[/\\]}, '_'), user.name.tr(' ', '_')[0, 122], "V#{version_id}"].join('_') + ".#{generator_type}"
    end

    def can_cancel?
      status_signature_awaiting?
    end

    def perform_cancellation
      self.status = :signature_cancelled

      # to be moved to adapters NativeEsignAdapter(requested_document).cancel
      if signature_usage.present?
        ActiveRecord::Base.transaction do
          signature_usage.cancelled!
          save!
        end
      else
        save!
      end
    end

    def cancel
      if can_cancel? && send_cancel_request_to_service.success?
        perform_cancellation
      else
        errors.add(:base, 'Failed to cancel the signature request')
        false
      end
    end

    def send_cancel_request_to_service
      if native_provider?
        ESignature.const_get(ESignature::SignatureService.e_signature_provider).new({ meta_data: { sign_request_id: signature_request_id } }).cancel_signature_request
      else
        ESignature::MarketplaceSignService.new(requested_document: self).cancel_signature_request
      end
    end

    def terminal_status?
      status.in?(TERMINAL_STATUSES)
    end

    def cancelled_at
      signature_meta['cancelled_at']
    end

    def expired_at
      signature_meta['expired_at']
    end

    def cancelled_by
      user_id = signature_meta['cancelled_by']
      User.find_by(id: user_id) if user_id.present?
    end

    def add_signature_meta(options)
      self.signature_meta = signature_meta.merge(options)
    end

    def assign_page_layout_and_coordinate_system_from_template!
      self.page_layout = document_template.page_layout.presence || {}
      self.coordinate_system = document_template.coordinate_system.presence || {}
    end

    def add_placeholder_meta(options)
      self.placeholder_meta = placeholder_meta.merge(options)
    end

    def presigned_url
      (attachment || draft_attachments.last).attachment_url_for_api
    end

    def resolved_properties
      {
        signatures: signature_meta['signatures'],
        placeholders: []
      }
    end

    def viewable?(user = User.current)
      ::DocumentGenerator::PermissionUtils.can_view_document?(self, user)
    end

    def generatable?(user = User.current)
      ::DocumentGenerator::PermissionUtils.can_generate_document?(self, user)
    end

    def deletable?(user = User.current)
      ::DocumentGenerator::PermissionUtils.can_delete_document?(self, user)
    end

    def signature_meta
      super || {}
    end

    def placeholder_meta
      super || {}
    end

    def page_layout
      super || {}
    end

    def coordinate_system
      super || {}
    end

    def esign_provider_name
      apps_by_id = MarketplaceConfig::MKP_EXTENSION_IDS.invert
      apps_by_id[self[:esign_app_id]]
    end

    def resolved_esign_app_id
      self[:esign_app_id] || document_template.resolved_esign_app_id
    end

    def native_provider?
      resolved_esign_app_id.eql?(::DocTemplate::Constants::NATIVE_APP_ID)
    end

    def custom_form
      return unless Account.current.esm_doc_list_view?

      document_template.form
    end

    def set_flexifield_form_id
      flexifield.form_id = custom_form.id
    end

    def custom_field_aliases
      return [] unless Account.current.esm_doc_list_view?

      custom_form.custom_fields.map(&:name)
    end

    def set_storage_app_id
      self.storage_app_id = document_template.storage_app_id
    end

    def fail_upload_if_storage_disabled
      return if storage_app_id.blank? || storage_app_enabled?(storage_app_id)
      self.storage_status = :upload_failed
      self.meta = (meta || {}).merge('storage_meta' => { 'error_code' => 'STORAGE_APP_DISABLED' })
    end

    def storage_configured?
      storage_app_id.present? && storage_status.present?
    end

    def storage_meta
      meta&.dig('storage_meta') || {}
    end

    def storage_meta_api
      return {} unless storage_configured?
      storage_meta.merge(
        storage_app_id: storage_app_id,
        storage_app_name: storage_app_name,
        storage_status: storage_status
      )
    end

    def storage_app_name(app_id = storage_app_id)
      MarketplaceConfig::MKP_EXTENSION_IDS.invert[app_id]
    end

    def to_esv2_json
      payload = as_json({
        root: false,
        tailored_json: true,
        only: [
          :id, :account_id, :created_at, :updated_at, :active, :restricted, :requested_item_id, :user_id, :owner_id, :group_id,
          :workspace_id, :restricted, :esign_app_id, :generated_at, :signed_at
        ],
        methods: [:name]
      })
      payload.merge!(
        status: self.class.statuses[status],
        document_template_id: document_template&.id,
        document_template_name: document_template&.name,
        requester_name: user&.name
      )
      custom_fields = custom_form.fields.map { |f| [f.column_name, custom_field[f.name]] }.to_h
      cf_label_prefixes = %w[cf_dropdown cf_lookup].freeze
      label_fields = custom_fields_hash.select { |f| cf_label_prefixes.any? { |name| f[:column].starts_with?(name) } }
      label_fields.each do |f|
        field_name = f[:column].gsub('dropdown', 'dropdown_label').gsub('lookup', 'lookup_label')
        payload[field_name] = f.dig(:value, :value)
      end
      payload.merge!(custom_fields)
      payload.to_json
    end

    # from CRUD methods override
    # remove all methods during esm_doc_list_view? cleanup

    def validate_required_fields?
      Account.current.esm_doc_list_view?
    end

    def validate_format_of_fields?
      Account.current.esm_doc_list_view?
    end

    def format_value_before_save
      return unless Account.current.esm_doc_list_view?
      super
    end

    def format_multi_select_fields
      return unless Account.current.esm_doc_list_view?
      super
    end

    def compute_formula_fields(is_update)
      return unless Account.current.esm_doc_list_view?
      super
    end

    def custom_field
      return {} unless Account.current.esm_doc_list_view?
      super
    end

    def custom_field=(custom_field_hash)
      return unless Account.current.esm_doc_list_view?
      super
    end

    # end form CRUD methods override

    private

    def rts_payload(trace_id)
      {
        context: { 'channel_name': "#{RTS_DOCUMENT_CHANNEL_NAME}#{requested_item.service_request.display_id}", 'ti': trace_id, 'context_type': DOCUMENT_RTS_EVENT_CONTEXT_TYPE },
        message: { payload: { event_type: 'requested_document', data: RequestedDocumentBlueprint.render_as_hash(self, view: :active_requested_document) } }
      }
    end

    def set_cancelled_audit
      add_signature_meta(cancelled_by: (User.current || Account.current.system_user_from_cache).id, cancelled_at: Time.current)
    end

    def populate_completion_fields
      service_request = requested_item.service_request
      self.generated_at = Time.current
      self.group_id = service_request.group_id
      self.workspace_id = service_request.workspace_id || Workspace.primary_workspace_display_id
      self.owner_id ||= (User.current || Account.current.system_user_from_cache).id  # Only set if not already set (e.g., from esign flow)
    end

    def populate_owner_for_esign
      self.owner_id ||= (User.current || Account.current.system_user_from_cache).id
    end

    def update_requested_item_stage
      stage = STATUS_TO_STAGE[status]
      return if stage.blank?
      requested_item.update(stage: Catalog::RequestedItem::DOCUMENT_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[stage])
    end

    def publishing?
      if Account.current&.esm_doc_list_view_m1?
        status_changed? && status_completed?
      else
        note_id_changed? && note_id.present?
      end
    end

    def mark_old_requested_documents_expired
      self.user_id = requested_item.service_request.requested_for
      requested_item.requested_documents.active.where.not(id: id).update(active: false)
    end

    def create_document_attachment_mappings
      attachment&.create_attachment_mapping
    end

    def remove_document_attachment_mappings!
      attachment&.delete_attachment_mapping
    end

    # TODO: Remove this method during esm_doc_list_view_m1 flag cleanup after all documents are migrated.
    # TODO: After migration, the callback should directly call remove_document_attachment_mappings!.
    def remove_note_attachment_mappings!
      # Support both old documents (attachments on note) and new documents (attachments on RequestedDocument)
      note.remove_attachment_mappings! if note.present?
      remove_document_attachment_mappings! if Account.current.esm_doc_list_view_m1?
    end

    def cleanup_attachments_and_note
      remove_document_attachment_mappings! if Account.current&.esm_doc_list_view_m1?

      return if note.blank?

      attachment_ids = note.attachments.ids
      AttachmentMapping.where(attachment_id: attachment_ids).destroy_all if attachment_ids.present?
      note.update!(deleted: true) if Account.current.esm_doc_list_view_m1? && !skip_note_deletion
    end

    def delete_helpdesk_note
      return if note.blank?
      note.update!(deleted: true)
    end

    def update_version
      self.version_id = requested_item.requested_documents.where.not(version_id: nil).maximum(:version_id).to_i + 1
    end

    def fup_limit_not_exceeded
      return unless version_id > MAX_REGENERATE_LIMIT
      errors.add(:base, "Limit exceeded for Regeneration. Maximum allowed is #{MAX_REGENERATE_LIMIT}.")
    end

    def storage_file_path
      (meta&.dig('storage_meta') || {}).dig('actual_storage_path') || ''
    end

    def storage_config_unaltered?
      storage_app_id.present? && storage_app_id == document_template.storage_app_id
    end

    def storage_dynamic_folder_path
      return unless storage_config_unaltered?
      storage_path = document_template.storage_config&.dig('storage_path')
      return if storage_path.blank?
      ::DocumentGenerator::StoragePathResolver.new(requested_item).resolve(storage_path)
    end
  end
end
