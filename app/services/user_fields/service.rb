# frozen_string_literal: true

module UserFields
  class Service
    attr_reader :current_user

    EXCLUDED_DEFAULT_FIELDS = %w[reporting_manager department_head change_department_head vip_user location_id ticket_workspace_head].freeze
    INCLUDED_CUSTOM_FIELD_TYPES = [:custom_text, :custom_paragraph, :custom_dropdown, :custom_phone_number].freeze
    # Virtual fields that don't exist as ContactFields but are valid prepopulation placeholders
    VIRTUAL_PREPOPULATION_FIELDS = %w[location_name department].freeze

    def initialize(current_user:)
      @current_user = current_user
    end

    def my_info
      UserBlueprint.render_as_json(current_user, { view: :my_info, root: :user })
    end

    def pre_population_user_placeholder_fields
      user_fields = fetch_user_fields
      filtered_fields = filter_user_fields(user_fields)
      { placeholders: [{id: 'logged_in_user', name: I18n.t('user.logged_in_user'), options: build_placeholder_hashes(filtered_fields)}] }
    end

    def pre_population_user_placeholder_fields_legacy
      user_fields = fetch_user_fields
      filtered_fields = filter_user_fields(user_fields)
      { logged_in_user: build_placeholder_arrays(filtered_fields) }
    end

    def fetch_source_field(placeholder)
      return if placeholder.blank?

      field_name = extract_requester_field_identifier(placeholder)

      # Return a virtual field marker for special fields that don't exist in contact_fields
      # These are valid prepopulation fields but resolved from UserBlueprint, not ContactField
      return OpenStruct.new(name: field_name, api_name: field_name, virtual_field: true) if virtual_field?(field_name)

      Account.current.all_contact_fields.find_by(name: field_name)
    end

    def extract_requester_field_identifier(prepopulation_value)
      return nil if prepopulation_value.blank?

      prepopulation_value.match(/\{\{requester\.(\w+)}}/)&.[] 1
    end

    def build_requester_placeholder(resolved_id)
      field_name = Account.current.all_contact_fields.find_by(id: resolved_id)&.name
      construct_placeholder_value(field_name)
    end

    def construct_placeholder_value(field_name)
      return nil if field_name.blank?

      "{{requester.#{field_name.to_s}}}"
    end

    private

    def virtual_field?(field_name)
      VIRTUAL_PREPOPULATION_FIELDS.include?(field_name)
    end

    def fetch_user_fields
      Account.current.contact_form.public_contact_fields_from_cache
    end

    def filter_user_fields(user_fields)
      user_fields.select do |user_field|
        not_in_excluded_default_fields = !EXCLUDED_DEFAULT_FIELDS.include?(user_field.name)
        present_in_included_custom_fields = user_field.default_field? || INCLUDED_CUSTOM_FIELD_TYPES.include?(user_field.field_type)
        not_in_excluded_default_fields && present_in_included_custom_fields
      end
    end

    def build_placeholder_hashes(user_fields)
      fields_array = user_fields.map do |user_field|
        { id: user_field.name, name: user_field.label, placeholder: "{{requester.#{user_field.name}}}" }
      end
      fields_array << {id: 'location', name: I18n.t('user.location'), placeholder: '{{requester.location_name}}'}
      fields_array
    end

    # ApplicationHelper#placeholder_list required array of four elements where the label at index 1, 2 are
    # being used for button and title. We kept the format same inorder to facilitate the existing functionality.
    def build_placeholder_arrays(user_fields)
      fields_array = user_fields.map do |user_field|
        ["{{requester.#{user_field.name}}}", user_field.label, user_field.label, user_field.name]
      end
      location_label = I18n.t('user.location')
      fields_array << ['{{requester.location_name}}', location_label, location_label, 'location']
      fields_array
    end
  end
end
