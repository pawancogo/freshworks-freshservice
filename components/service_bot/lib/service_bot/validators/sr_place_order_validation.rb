# frozen_string_literal: true

module ServiceBot
  module Validators
    class SrPlaceOrderValidation
      include ServiceBot::Helpers::FormValidationHelper
      include Helpdesk::Permission::Ticket

      after_initialize :set_custom_fields_validations, :sanitize_custom_fields_param

      validates :quantity, numericality: {only_integer: true, greater_than: 0}, allow_blank: true
      validates :requester_email, presence: {message: I18n.t('answer_bot.validation_messages.required_field')}
      validates :requester_email, length: {maximum: MAX_LENGTH_STRING}, format: {with: AccountConstants::EMAIL_VALIDATOR, message: I18n.t('answer_bot.validation_messages.invalid_email')}, if: -> { @requester_email.present? }
      validate :requester_email_domain
      validate :utf8_invalid_sequences, if: -> { Account.current.service_request_description? }

      attr_accessor :quantity, :requester_email, :params
      attr_reader :description

      def initialize(params:, item:, freddy_feedback:)
        run_callbacks :initialize do
          @item = item
          @params = params
          @freddy_feedback = freddy_feedback
        end
      end

      def construct_form_params
        return {} unless valid?
        form_params = {
            requested_item_values: requested_item_values_param,
            requester_email: requester_email,
            # As per acceptance criteria we are not showing requested_for field in sr form
            # If user place request by replacing requester field with someone else's email,
            # then the ticket that is created will have the requester email as the one entered by the user.
            # "requested_for" becomes the same email as requester email
            requested_for: requester_email,
            id: @item.display_id
        }.tap do |result|
          result[:description] = description if description
        end
        form_params.with_indifferent_access
      end

      def requested_item_values_param
        requested_params = { item_id: @item.id, selected: 'true', freddy_trace_id: @freddy_feedback[:trace_id], event_source: @freddy_feedback[:event_source], feedback_type: 'service_item_suggest', conversation_id: @freddy_feedback[:conversation_id]}
        requested_params[:quantity] = quantity if quantity.present? and @item.is_quantity_visible?
        requested_params[:requested_item_value_attributes] = @custom_field_params
        {"#{@item.display_id}" => requested_params}
      end

      private

      def utf8_invalid_sequences
        utf8_seq_obj = Utils::Utf8::SequenceValidation.new(description: description, return_error_string: "invalid byte sequence in description")
        errors.add(:utf8_invalid_sequences, utf8_seq_obj.error) unless utf8_seq_obj.validate?
      end

      def set_custom_fields_validations
        item_custom_fields.each do |field|
          validate_field(field)
          validate_section_fields(field) if field.has_section?
        end
      end

      def requester_email_domain
        return if User.current.agent? || can_create_ticket?(@params[:requester_email])
        errors.add(:email, 'invalid_requester_email')
      end

      def sanitize_custom_fields_param
        custom_form_field_names = []
        item_custom_fields.each do |field|
          custom_form_field_names += sanitize_input_fields(field)
          custom_form_field_names += sanitize_section_fields(field) if field.has_section?
          custom_form_field_names += sanitize_nested_fields(field) if field.nested_fields
        end
        @custom_field_params = @params.slice(*custom_form_field_names.map(&:to_sym))
      end

      def item_custom_fields
        @item_custom_fields ||= @item.servicebot_fields
      end

      def section_fields_names(fields)
        section_fields = []
        fields.each do |section_field|
          section_fields << section_field.name
          section_fields += sanitize_nested_fields(section_field) if section_field.nested_fields
        end
        section_fields
      end

      def sanitize_nested_fields(field)
        field.nested_fields.map(&:name)
      end

      def validate_section_fields(section_field)
        section_field.fields.each { |field| @params[field.name.to_sym].present? && validate_field(field) }
      end

      def sanitize_input_fields(field)
        field.dom_type.eql?( 'date') ? %W[#{field.name}_date #{field.name}_time] : [field.name]
      end

      def sanitize_section_fields(field)
        section_fields_names(field.section_for(@params[field.name.to_sym]))
      end
    end
  end
end
