# frozen_string_literal: true
module Va
  module Reader
    class ItamFieldsUtil
      extend Workflow::ReaderNodeFieldsUtil

      def self.nodes_data(ci_type)
        fields = Va::Reader::ItamReaderFieldsProvider.call(ci_type)
        fields.each_with_object([]) do |field, fields_list|
          @itam_reader_field = true
          @reader_field_context = field.with_indifferent_access
          fields_list.push(reader_field_for_lookup_value_placeholder) if reader_lookup_field?
          fields_list.push(reader_field_for_user_email_placeholder) if reader_user_lookup_field?
          fields_list.push(reader_field_with_ui_metadata)
          @itam_reader_field = false
        end
      end
    end
  end
end
