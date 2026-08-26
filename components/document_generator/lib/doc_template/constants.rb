# frozen_string_literal: true

module DocTemplate
  module Constants
    TEMPLATE_STATE = {
      active: 1,
      inactive: 0
    }
    TEMPLATE_STATE_BY_ID = TEMPLATE_STATE.invert.freeze
    DOCUMENT_TEMPLATE_WS_LIMIT = 150
    MAX_TEXT_LIMIT = 2000
    NATIVE_APP_ID = 0
    NATIVE_APP = 'native'.freeze
    NEW_MAX_DESCRIPTION_TEXT_LIMIT = 650
    SUPPORTED_ATTACHMENT_TYPE = %w(.docx)
    PERMITTED_PARAMS = [
      :name, :description, :state, :attachment, :restricted, :esign_app_id,
      :mark_service_items_as_draft, :storage_app_id, :delete_documents_on_ticket_delete,
      storage_config: [:storage_path],
      signature_info: [:name, :id, :x, :y, :height, :width, :page, :order],
      form: [
        { deleted_field_ids: [] },
        fields: [
          :id, :label, :required, :type, :position,
          { deleted_choice_ids: [] },
          choices: [:id, :position, :value],
          field_options: [:data_source, :display_attribute]
        ]
      ]
    ]
    PERMITTED_INDEX_FILTER_PARAMS = %w(workspace_id include).freeze
    INDEX_FILTER_VALID_INCLUDES = %w(service_items_count first_service_item).freeze
    SAMPLE_FIXTURE_PATH = 'data/doc_templates/sample_doc_template.docx'
    ACCEPTABLE_USE_OF_ASSET_DOC_PATH = 'data/doc_templates/Acceptable terms of use for an asset.docx'
    NEW_SOFTWARE_ACCESS_REQUEST_DOC_PATH = 'data/doc_templates/New software access request.docx'
    EMPLOYEE_VERIFICATION_LETTER_DOC_PATH = 'data/doc_templates/Employment verification letter.docx'
    REQUEST_FOR_VISA_DOC_PATH = 'data/doc_templates/Request for VISA letter.docx'
    EMPLOYMENT_OFFER_LETTER_DOC_PATH = 'data/doc_templates/Employment Offer Letter.docx'
    CREDIT_CARD_USAGE_DOC_PATH = 'data/doc_templates/Corporate Credit card usage terms.docx'
    VISITOR_FORM_DOC_PATH = 'data/doc_templates/Visitor form.docx'
    EXPENSE_REIMBURSEMENT_DOC_PATH = 'data/doc_templates/Expense Reimbursement update.docx'
    NDA_DOC_PATH = 'data/doc_templates/NDA.docx'
    TRAINING_REQUEST_DOC_PATH = 'data/doc_templates/Training request approval letter.docx'
    ESIGN_CANVAS_TYPE = 'png'
    ESIGN_PROVIDER =  MarketplaceConfig::MKP_EXTENSION_IDS.merge('native' => NATIVE_APP_ID).invert
    # Regex for invalid characters in placeholders
    INVALID_PLACEHOLDER_CHARS_REGEX = /[\{\}\n\r<>\\]/
    # Regex for restricted characters in the folder names of the storage path
    RESTRICTED_STORAGE_FOLDER_NAMES_CHARS_REGEX = /[\\:;*?"<>|]/
    PLACEHOLDER_MIN_LENGTH = 1
    PLACEHOLDER_MAX_LENGTH = 256
    PLACEHOLDER_MIN_COUNT = 1
    PLACEHOLDER_MAX_COUNT = 250
    EXTRACT_PLACEHOLDER_REGEX = /^\{\{\s*(.*?)\s*\}\}$/
    TEMPLATES_BY_WORKSPACE = {
      hr: [
        ['Employee verification letter', EMPLOYEE_VERIFICATION_LETTER_DOC_PATH],
        ['Travel letter for VISA', REQUEST_FOR_VISA_DOC_PATH],
        ['Employment Offer letter', EMPLOYMENT_OFFER_LETTER_DOC_PATH]
      ],
      it: [
        ['Acceptable terms of use of an asset', ACCEPTABLE_USE_OF_ASSET_DOC_PATH],
        ['New Software access request', NEW_SOFTWARE_ACCESS_REQUEST_DOC_PATH]
      ],
      facilities: [
        ['Corporate credit card usage terms', CREDIT_CARD_USAGE_DOC_PATH],
        ['Visitor form', VISITOR_FORM_DOC_PATH]
      ],
      all_purpose: [
        ['Employee verification letter', EMPLOYEE_VERIFICATION_LETTER_DOC_PATH],
        ['Training request approval', TRAINING_REQUEST_DOC_PATH]
      ],
      blank_template: [
        ['Employee verification letter', EMPLOYEE_VERIFICATION_LETTER_DOC_PATH],
        ['Training request approval', TRAINING_REQUEST_DOC_PATH]
      ],
      legal: [
        ['NDA', NDA_DOC_PATH],
        ['Corporate credit card usage terms', CREDIT_CARD_USAGE_DOC_PATH]
      ],
      finance: [
        ['Expense reimbursement letter', EXPENSE_REIMBURSEMENT_DOC_PATH],
        ['Corporate credit card usage terms', CREDIT_CARD_USAGE_DOC_PATH]
      ]
    }.freeze
    MAX_PER_PAGE = 30
    DEFAULT_COORDINATE_SYSTEM = { origin: 'top_left', unit: 'pt' }.freeze
    ESIGN_PROVIDERS_DISPLAY_NAMES = {
      'native' => 'Native',
      'docusign_esign' => 'Docusign',
      'dropboxsign_esign' => 'Dropbox Sign',
      'adobesign_esign' => 'Adobe Acrobat Sign'
    }.freeze
    STORAGE_PROVIDERS_DISPLAY_NAMES = {
      'sharepoint_document' => 'SharePoint',
      'gdrive_document' => 'Gdrive'
    }.freeze
  end
end
