module ApiConstants
  # ControllerConstants
  DEFAULT_PAGINATE_OPTIONS = {
    per_page: 30,
    max_per_page: 100,
    page: 1,
    offset: 0
  }

  # https://github.com/mislav/will_paginate/blob/master/lib/will_paginate/page_number.rb
  PAGE_MAX = WillPaginate::PageNumber::BIGINT
  MAX_BULK_ITEMS = 100
  DEFAULT_PARAMS = %w(version format k id).freeze
  DEFAULT_INDEX_FIELDS = %w(version format k id per_page page order_by order_type offset).freeze
  DEFAULT_SEARCH_FIELDS = %w(q type format version k).freeze
  PAGINATE_FIELDS = %w(page per_page).freeze
  UPLOADED_FILE_TYPE = ActionDispatch::Http::UploadedFile

  TIME_UNITS = %w(hours minutes seconds).freeze # do not change the order.
  ATTACHMENT_SUPPORTED_FILE_TYPES = %w[.doc .docx .pdf .txt .pps .ppsx .ppt .pptx .jpeg .jpg .png .tif .tiff .xls .xlsx .mp3 .mp4 .wav .zip .csv .msg .oft .json .mov .svg].freeze
  DEMOSITE_URL = AppConfig['demo_site'][Rails.env]
  WORKSPACE_FIELD = %w(workspace_id)

  # ValidationConstants
  EMAIL_REGEX = AccountConstants::EMAIL_REGEX
  EMAIL_VALIDATOR = AccountConstants::EMAIL_VALIDATOR
  MB = 1024 * 1024
  CLOUD_ATTACHMENT_FIELDS = %w(attachment_url name provider).freeze
  DEFAULT_CATEGORY_FIELDS = [:category, :sub_category, :item_category]
  LOAD_OBJECT_EXCEPT = [:create, :index, :filtered_index, :search] +
                       TimeEntryConstants::LOAD_OBJECT_EXCEPT +
                       Ticket::ConversationConstants::LOAD_OBJECT_EXCEPT +
                       Software::AppInstallationConstants::LOAD_OBJECT_EXCEPT + 
                       Software::AppCategoryConstants::LOAD_OBJECT_EXCEPT +
                       ChangeManagementConstants::LOAD_OBJECT_EXCEPT +
                       AnalyticReportsConstants::LOAD_OBJECT_EXCEPT +
                       ContactConstants::LOAD_OBJECT_EXCEPT +
                       Ticket::RequestItemsConstants::LOAD_OBJECT_EXCEPT +
                       User::LOAD_OBJECT_EXCEPT +
                       Cmdb::ProductConstants::LOAD_OBJECT_EXCEPT +
                       Cmdb::VendorConstants::LOAD_OBJECT_EXCEPT

  ALLOWED_DOMAIN = AppConfig['base_domain'][Rails.env]
  MAX_LENGTH_STRING = 255
  MAX_LENGTH_TEXT = 65535
  MAX_RTE_LENGTH_TEXT = 1024 * 1024 # 1 MB in bytes

  MAX_INT_VALUE = 2147483647

  MAX_VALUE_DECIMAL = 99999999.99 # mysql decimal(10,2)

  TAG_MAX_LENGTH_STRING = 50
  CACHE_VERSION = { v2: 'V2', v3: 'V3' }.freeze

  PRIVILEGES_WITH_OWNEDBY = ABILITIES.values.flatten.select(&:owned_by).map(&:name).uniq

  # Wrap parameters args
  WRAP_PARAMS = [exclude: [], format: :json].freeze

  UTC = 'UTC'.freeze

  URL_REGEX = %r{^(?:(?:(?:https?|ftp):)?//)(?!(?:169\.254\.3\.65|172\.30\.3\.13))(?:(?!(?:10|127)(?:\.\d{1,3}){3})(?!(?:169\.254|192\.168)(?:\.\d{1,3}){2})(?!172\.(?:1[6-9]|2\d|3[0-1])(?:\.\d{1,3}){2})(?:[1-9]\d?|1\d\d|2[01]\d|22[0-3])(?:\.(?:1?\d{1,2}|2[0-4]\d|25[0-5])){2}(?:\.(?:[1-9]\d?|1\d\d|2[0-4]\d|25[0-4]))|(?:(?:[a-z0-9\u00A1-\uFFFF][a-z0-9\u00A1-\uFFFF_\-]{0,62})?[a-z0-9\u00A1-\uFFFF]\.)+(?:[a-z\u00A1-\uFFFF]{2,}\.?))(?::\d{2,5})?(?:[/?#]\S*)?$}
  DURATION_REGEX = /^(([0-9]\d*(\.\d+)?)|([0-9]\d*[h]\s[0-9]\d*[m])|([0-9]\d*(\.\d+)?[h])|[0-9]\d*[m]|(^$))$/
  FRESH_CALLER_DOMAIN_REGEX = /\A([a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)*[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\z/
  VALUE_NOT_DEFINED = :value_not_defined

  ORDER_TYPE = ['asc', 'desc', :asc, :desc, :ASC, :DESC, 'ASC', 'DESC'].freeze

  MIN_SUGGEST_TERM_LENGTH = 2
  MAX_SUGGEST_RESULTS = 10

  TABLE_UI_FIELDS = [:name,:position,:label,:selected,:fixed,:custom_label_feature,:custom_label]
  USER_SHOW_FIELDS = %w('email').freeze

  ALLOWED_CONTENT_TYPES_WITH_ATTACHMENTS = {
    create: [:json, :multipart_form],
    update: [:json, :multipart_form]
  }
  
end.freeze
