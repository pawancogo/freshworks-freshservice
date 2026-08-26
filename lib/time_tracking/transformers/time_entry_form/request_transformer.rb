# frozen_string_literal: true

module TimeTracking
  module Transformers
    module TimeEntryForm
      class RequestTransformer < ApplicationService
        include TimeTracking::Utils

        attr_accessor :request_hash, :options

        def initialize(request_hash = nil, options = {})
          @request_hash = request_hash
          @options = options
        end

        def call
          @time_entry_fields = request_hash.dig(:fields) || []
          @time_entry_fields = @time_entry_fields.each_with_object([]) do |time_entry_field, array|
            # Update field keys -> FS to LEGO
            time_entry_field = update_keys(time_entry_field)

            time_entry_field[:label] = default_translated_label(time_entry_field[:name].to_sym) if default_field?(time_entry_field)

            array << time_entry_field
          end

          request_hash[:fields] = @time_entry_fields
          request_hash
        end

        def update_keys(time_entry_field)
          time_entry_field[:name] = 'workable_id' if time_entry_field[:name].eql?('task_id')
          time_entry_field
        end
      end
    end
  end
end
