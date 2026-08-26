# frozen_string_literal: true

module DocumentGenerator
  class TemplateValidation < ApiValidation
    include DocTemplate::Constants
    attr_accessor :name, :description, :state, :workspace_id, :configs, :attachment, :item, :restricted, :storage_app_id, :storage_config

    validate  :check_doc_template_limit, on: :create
    validate :validate_state_update, on: :update
    validates :name, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
    validates :restricted, data_type: { rules: 'Boolean' }, unless: -> { Account.current.old_sandbox? }
    validates :description,
              data_type: { rules: String, allow_nil: true },
              custom_length: {
                maximum: -> { NEW_MAX_DESCRIPTION_TEXT_LIMIT },
                message: :too_long
              }
    validates :state, required: false, custom_inclusion: { in: DocumentTemplate.states.keys }
    validates :workspace_id, required: true, data_type: {rules: Integer}, exclusion: { in: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] }
    validates :attachment, data_type: { rules: Integer, allow_nil: true}
    validates :configs, data_type: {rules: Hash, allow_nil: true },
      hash: {
        signature_info: {
          data_type: { rules: Array, allow_nil: true },
          array: {
            data_type: { rules: Hash, allow_nil: true },
            hash: {
              name: { data_type: {rules: String}, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short } },
              id: { data_type: {rules: Integer} },
              x: { custom_numericality: { force_allow_string: true, allow_nil: true, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL }  },
              y: { custom_numericality: { force_allow_string: true, allow_nil: true, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL } },
              height: { custom_numericality: { force_allow_string: true, allow_nil: true, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL } },
              width: { custom_numericality: { force_allow_string: true, allow_nil: true, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL }  },
              page: { data_type: {rules: Integer} },
              order: { data_type: {rules: Integer} }
            }
          }
        }
      }
    validates :storage_app_id, data_type: { rules: Integer, allow_nil: true }
    validates :storage_config, data_type: { rules: Hash, allow_nil: true },
      hash: {
        storage_path: { data_type: { rules: String }, required: false }
      }, if: -> { storage_app_id.present? }

    def initialize(request_params, item = nil)
      @item = item
      super(request_params, item)
    end

    private

    def check_doc_template_limit
      errors.add(:document_template, I18n.t('js_translations.workspace.validation.max_limit')) if Workspace.current.document_templates.length > DOCUMENT_TEMPLATE_WS_LIMIT
    end

    def validate_state_update
      errors.add(:document_template, I18n.t('js_translations.document_template.attachment_mandatory')) if DocumentTemplate.states[state].to_s.to_bool && item.attachment.blank? && attachment.blank?
    end
  end
end
