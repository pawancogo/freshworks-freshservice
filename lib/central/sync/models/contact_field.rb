# frozen_string_literal: true

module Central::Sync::Models
  class ContactField < Base
    attr_reader :id

    FILTER_ATTRIBUTES = {
      between: {
        created_at: 'contact_fields',
        updated_at: 'contact_fields'
      },
      in: {
        id: 'contact_fields',
      }
    }.deep_freeze

    def initialize(args)
      super(args)
      @id = args[:id]
    end

    private

    def association
      :contact_fields
    end

    def query_conditions
      query = super
      query.concat(' AND ') if query.present?
      query.concat("contact_fields.field_type >= #{CustomFields::Constants::MAX_DEFAULT_FIELDS}")
    end
  end
end
