# frozen_string_literal: true
class Client
  module Constants
    extend ActiveSupport::Concern

    PERMITTED_PARAMS = [:name, :description, :primary, :state, :template_type, :seed_data, :restricted, preferences: {},
                        metadata: [:location_id, :email_domains, :support_portal_id, custom_fields: {},
                                   primary_contact: [:first_name, :last_name, :phone, :email],
                                   location: [:name, :contact_name, :email, :phone,
                                              address: [:line1, :city, :state, :zipcode, :country]]]]
    LIMIT = 5000
    DEFAULT_ORDER = 'updated_at'
    DEFAULT_ORDER_TYPE = 'desc'

    NUMBER_OF_CLIENT_ALLOWED_FOR_USERS = 1
    NUMBER_OF_DEPARTMENT_ALLOWED_FOR_USERS = 1

    MSP_CLIENT_DISPLAY_ID = 3
    SEEDED_CLIENT_DISPLAY_IDS = [1, 2, 3].freeze
    CLIENT_RETENTION_PERIOD = 1.week

    READ_ONLY_CLIENT_DISPLAY_IDS = SEEDED_CLIENT_DISPLAY_IDS.reject { |id| id == MSP_CLIENT_DISPLAY_ID }

    # Maps primary contact field names from the client to their corresponding internal field names in the form.
    # This mapping is used to translate external field names to the internal representation.
    #
    # @return [Hash<String, String>] a hash mapping external primary contact field names to internal field names
    PRIMARY_CONTACT_FIELD_MAPPING = {
      'p_c_first_name' => 'first_name',
      'p_c_last_name' => 'last_name',
      'p_c_email' => 'email',
      'p_c_phone' => 'phone'
    }.freeze

    # Maps location field names from the client to their corresponding internal field names in the form.
    # This mapping is used to translate external field names to the internal representation.
    #
    # @return [Hash<String, String>] a hash mapping external location field names to internal field names
    LOCATION_FIELD_MAPPING = {
      'loc_name' => 'name',
      'loc_contact_name' => 'contact_name',
      'loc_phone' => 'phone',
      'loc_email' => 'email'
    }.freeze

    # Maps location address field names from the client to their corresponding internal field names in the form.
    # This mapping is used to translate external field names to the internal representation.
    #
    # @return [Hash<String, String>] a hash mapping external location address field names to internal field names
    LOCATION_ADDRESS_FIELD_MAPPING = {
      'loc_address' => 'address1',
      'loc_country' => 'country',
      'loc_state' => 'state',
      'loc_city' => 'city',
      'loc_zipcode' => 'zip'
    }.freeze

    EVENT_TYPE = {
      client_deactivated: 'client_deactivated',
      email_domains_updated: 'email_domains_updated',
      portal_mapping_updated: 'portal_mapping_updated'
    }.freeze

    DEFAULT_FIELD_MAPPING = {
      'portal' => 'support_portal_id'
    }.freeze

    DEFAULT_INDEX_FIELDS = %w(es_search query_hash filter query).freeze

    UNSUPPORTED_FIELDS_FOR_IMPORT = %w(portal).freeze
  end
end
