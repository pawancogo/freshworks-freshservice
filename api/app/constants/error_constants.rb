module ErrorConstants
  API_ERROR_CODES = {
    missing_field: %w(missing_field fill_a_mandatory_field),
    duplicate_value: ['has already been taken', 'already exists in the selected category', 'Email has already been taken', 'email_already_taken', 'already exists in the selected category.', 'duplicate_external_id', 'taken'],
    invalid_field: ['invalid_field'],
    datatype_mismatch: %w(datatype_mismatch per_page_invalid array_datatype_mismatch max_number_exceeded),
    invalid_size: ['invalid_size'],
    incompatible_field: ['incompatible_field'],
    inaccessible_field: ['inaccessible_field'],
    inaccessible_value: ['inaccessible_value'],
    access_denied: ['access_denied']
  }.freeze

  API_MESSAGE_VALUES = {
    taken: :'has already been taken'
  }

  API_HTTP_ERROR_STATUS_BY_CODE = {
    duplicate_value: 409,
    access_denied: 403,
    not_found: 404,
    unprocessible_entity: 422
  }.freeze

  # Reverse mapping, this will result in:
  # {'has already been taken' => :duplicate_value,
  # 'already exists in the selected category' => :duplicate_value
  # 'can't be blank' => :invalid_value
  # ...}
  API_ERROR_CODES_BY_VALUE = Hash[*API_ERROR_CODES.flat_map { |code, errors| errors.flat_map { |error| [error.to_sym, code] } }].with_indifferent_access.freeze

  DEFAULT_CUSTOM_CODE = 'invalid_value'.freeze
  DEFAULT_HTTP_CODE = 400

  # http://stackoverflow.com/questions/16621073/when-to-use-symbols-instead-of-strings-in-ruby
  # Deep Symbolizing keys as this is not dynamically generated data.
  # Moreover, construction is faster & comparison is faster.
  ERROR_MESSAGES = YAML.load_file(File.join(Rails.root, 'config', 'locales', 'en', 'errors.yml'))['en']['errors']['messages'].with_indifferent_access.freeze
end
