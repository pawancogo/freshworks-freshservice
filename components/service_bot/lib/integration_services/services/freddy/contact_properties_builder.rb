# frozen_string_literal: true

module IntegrationServices
  module Services
    module Freddy
      module ContactPropertiesBuilder
        STANDARD_FIELD_ACCESSORS = {
          'first_name' => :first_name,
          'last_name' => :last_name,
          'email' => :email,
          'phone' => :phone,
          'mobile' => :mobile,
          'job_title' => :job_title,
          'twitter_id' => :twitter_id,
          'description' => :description
        }.freeze

        private

        def build_contact_properties(user)
          return {} unless user

          properties = {}

          STANDARD_FIELD_ACCESSORS.each do |name, accessor|
            value = user.try(accessor)
            properties[name] = value.to_s if value.present?
          end

          user.custom_field&.each do |name, value|
            next if value.nil?

            str_value = value.is_a?(Time) ? value.utc.iso8601 : value.to_s
            properties[name] = str_value if str_value.present?
          end

          properties
        end
      end
    end
  end
end
