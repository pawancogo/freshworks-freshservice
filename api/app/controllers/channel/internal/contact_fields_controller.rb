# frozen_string_literal: true

module Channel
  module Internal
    class ContactFieldsController < ::ApiApplicationController
      include Channel::Internal::InternalServicesConcern

      def index
        fields = current_account.contact_form.contact_fields_from_cache
        @json_response = ContactFieldBlueprint.render(fields, view: :internal_channel, root: :contact_fields)
        render '/json_response'
      end

      private

      def load_objects
      end

      def validate_filter_params
      end
    end
  end
end
