# frozen_string_literal: true

module ServiceBot
  module Services
    class SrFormHandler
      include ServiceBot::Helpers::FormFieldsHelper

      ROOT_FIELD_NAMES = %w(requester_email quantity).freeze

      def initialize(item, params = {}, errors = nil)
        @item = item
        @params = params
        @errors = errors
      end

      # IMPORTANT:: This is service is not supported for catalog items which have
      # 1. Loaner Items
      # 2. Bundle Items
      # 3. Lookup Fields
      # 4. Dependent Fields
      # 5. Dynamic Sections
      def build
        custom_fields = @item.servicebot_fields
        form_fields_data = construct_form_fields_data(custom_fields)
        # TODO parent_field_errors - we can remove this logic when MSTeams Support Adaptive Card 1.3 version which supports client side input validation of Input types
        {form_fields_data: form_fields_data, parent_field_errors: check_parent_field_errors(ROOT_FIELD_NAMES), parent_field_values: get_parent_field_values(ROOT_FIELD_NAMES)}
      end

      private

      def construct_form_fields_data(custom_fields)
        form_fields_data = []
        custom_fields.each do |field|
          break if field.lookup_field? && field.dependent? && field.dom_type == 'dropdown' && field.has_section?
          dom_type = field.dom_type.to_sym
          case dom_type
          # Input.Number will accept only whole numbers in value property (32 bit integer max value and numbers above 32 bit will cause integer overflow in MSTeam)
          # but it will return the value as string when submitting the form
          # Due to this limitation we are using Input.Text filed for both decimal and numbers
          when :text, :url, :paragraph, :decimal, :number
            form_fields_data << text_field_data(field, dom_type, true)
          when :dropdown
            form_fields_data << drop_down_data(field, true)
          when :checkbox
            form_fields_data << check_box_data(field)
          when :date
            form_fields_data << date_field_data(field, true)
          else
            # Other type of fields like dependent,dynamic fields are not supported
          end
        end
        form_fields_data
      end

      def field_label(field)
        "#{field.label}#{' *' if field.required && !@params[:v2_flow]}"
      end

      def field_default_value(field_name)
        case field_name
        when 'requester_email'
          User.current.email
        when 'quantity'
          '1'
        else
          ''
        end
      end
    end
  end
end
