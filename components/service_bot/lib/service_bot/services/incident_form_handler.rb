# frozen_string_literal: true

module ServiceBot
  module Services
    class IncidentFormHandler
      include ServiceBot::Helpers::FormFieldsHelper
      include MspContentChange

      ROOT_FIELD_NAMES = %w(requester subject description).freeze
      FIRST_CHOICE_DEFAULT_DD_FIELDS = [:default_status, :default_urgency, :default_impact, :default_priority].freeze

      def initialize(params = {}, errors = nil, mandatory = true)
        @params = params
        @params = @params.to_h.with_indifferent_access if @params.respond_to?(:to_h)
        @errors = errors
        @mandatory = mandatory
      end

      # IMPORTANT:: This service is not supported for incident forms which have
      # 1. Dynamic Sections
      # 2. Dependent Fields
      # Custom Translations is not supported.
      # Requester, Subject, Description are root fields and are directly included in template. Source should be 'MS Teams' and is not visible in form.
      def build
        form_fields_data = construct_form_fields_data(incident_fields)
        # TODO parent_field_errors - we can remove this logic when MSTeams Support Adaptive Card 1.3 version which supports client side input validation of Input types
        {form_fields_data: form_fields_data, parent_field_errors: check_parent_field_errors(ROOT_FIELD_NAMES), parent_field_values: get_parent_field_values(ROOT_FIELD_NAMES)}
      end

      private

      def construct_form_fields_data(fields)
        form_fields_data = []
        fields.each do |field|
          # Category is nested field.
          break if field.nested_field? || field.has_section? || field.field_type.to_sym.eql?(:default_category)
          form_fields_data << get_field_data(field)
        end
        form_fields_data
      end

      def incident_fields
        @params[:v2_flow] ? incident_fields_v2 : incident_fields_v1
      end

      def incident_fields_v1
        ServiceBot::IncidentFields.new(skipped_fields: skipped_fields, channel: :msteams).call
      end

      def incident_fields_v2
        ServiceBot::IncidentFields.new(requester_scope: User.current.customer?, skipped_fields: [:default_source], default_fields: default_fields, channel: :msteams).call
      end

      def skipped_fields
        default_fields + [:default_source]
      end

      def default_fields
        [:default_requester, :default_subject, :default_description]
      end

      def get_field_data(field)
        dom_type = field.dom_type.to_sym
        case dom_type
        # Input.Number will accept only whole numbers in value property (32 bit integer max value and numbers above 32 bit will cause integer overflow in MSTeam)
        # but it will return the value as string when submitting the form
        # Due to this limitation we are using Input.Text filed for both decimal and numbers
        when :text, :paragraph, :html_paragraph, :decimal, :number, :requester
          text_field_data(field, dom_type, false)
        when :dropdown, :dropdown_blank
          return department_field_data(field) if custom_department_choices?(field)
          first_choice_default = FIRST_CHOICE_DEFAULT_DD_FIELDS.include?(field.field_type.to_sym)
          drop_down_data(field, false, first_choice_default)
        when :checkbox
          check_box_data(field)
        when :date
          date_field_data(field, false)
        else
          # Other type of fields are not supported
        end
      end

      # Custom Translations is not supported.
      def field_label(field)
        User.current.agent? ? agent_field_label(field) : field.label_in_portal
      end

      def agent_field_label(field)
        return field.field_type.eql?('default_department') ? I18n.t(msp_content("ticket_fields.fields.#{(field.name)}"))
        : I18n.t("ticket_fields.fields.#{(field.name)}") if field.is_default_field?
        field.label
      end

      def field_default_value(field_type)
        @params[field_type] || ''
      end

      def custom_department_choices?(field)
        field.field_type.to_sym.eql?(:default_department) && WorkspaceStrategies::Helpers::ServiceBot.fetch('custom_department_choices?', @params['requester'])
      end

      def department_field_data(field)
        requester_user = Account.current.users.find_by(email: @params['requester'])
        if User.current.customer?
          custom_choices = requester_user ? requester_user.departments.collect { |e| [e.name, e.id] } : []
        else
          deps = WorkspaceStrategies::Scoper::Base.new(mod: :departments, workspace: Workspace.current).call
          custom_choices = deps.collect { |e| [e.name, e.id] }
        end
        drop_down_data(field, false, false, custom_choices)
      end
    end
  end
end
