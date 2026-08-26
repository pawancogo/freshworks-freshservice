# frozen_string_literal: true

module ServiceBot
  module Validators
    class RaiseIncidentValidation
      include ServiceBot::Helpers::FormValidationHelper
      include Helpdesk::Permission::Ticket

      after_initialize :set_fields_validations

      validates :requester, presence: {message: I18n.t('answer_bot.validation_messages.required_field')}
      validates :requester, length: {maximum: MAX_LENGTH_STRING}, format: {with: AccountConstants::EMAIL_VALIDATOR, message: I18n.t('answer_bot.validation_messages.invalid_email')}, if: -> { @requester.present? }
      validate :valid_requester_email, if: -> { User.current.customer? }
      validate :validate_agent_group, if: -> { @agent.present? && @group.present? }
      validate_for_account :validate_requester, mode: :msp

      attr_accessor :requester, :subject, :params

      def initialize(params, requester_scope = false, mandatory = true, channel = nil)
        run_callbacks :initialize do
          @requester_scope = requester_scope
          @params = params
          @params = @params.to_h.with_indifferent_access if @params.respond_to?(:to_h)
          @mandatory = mandatory
          @channel = channel
        end
      end

      # We show subject and description in the form irrespective of mandatory status. (Root Fields)
      # We show workspace dropdown in the ticket creation form if multiworkspace_enabled?
      def sanitize_fields_param
        incident_form_field_names = []
        incident_fields(requester_scope: @requester_scope, channel: @channel).each do |field|
          case
          when field.dom_type == 'date'
            sanitize_date_fields(incident_form_field_names, field)
          when field.has_section?
            sanitize_input_fields(incident_form_field_names, field)
            sanitize_section_fields(incident_form_field_names, field)
          when field.nested_ticket_fields.present?
            sanitize_input_fields(incident_form_field_names, field)
            sanitize_nested_fields(incident_form_field_names, field)
          else
            sanitize_input_fields(incident_form_field_names, field)
          end
        end
        incident_form_field_names << 'subject' unless incident_form_field_names.include?('subject')
        incident_form_field_names << 'description' unless incident_form_field_names.include?('description')
        parse_json_values
        incident_form_field_names << 'workspace_id' if Workspace.multi_workspace_mode?
        incident_form_field_names << 'attachments' if Account.current.mee_multi_modal_support?
        @params.slice(*incident_form_field_names.map(&:to_sym))
      end

      private

      def incident_fields(params)
        ServiceBot::IncidentFields.new(**params).call
      end

      # Validates requester field separately as it is mandatory root field. Department field can not be mandatory depending on requester.
      def set_fields_validations
        incident_fields({skipped_fields: [:default_requester], channel: @channel}).each do |field|
          case
          when dept_validation_required?(field)
            singleton_class.public_send(:validate, :validate_department)
          when field.has_section?
            section = field.picklist_values.find_by(value: @params[field.name]).section
            next if section.blank?
            section.required_section_fields.each { |section_field| validate_field(section_field) }
          else
            validate_field(field, true)
          end
        end
      end

      def validate_agent_group
        agent_user = Account.current.users.technicians.find_by(id: @agent)
        errors.add(:agent, I18n.t('answer_bot.validation_messages.invalid_agent')) unless agent_user.group_ids.include?(@group.to_i)
      end

      def valid_requester_email
        errors.add(:email, 'invalid_requester_email') unless can_create_ticket?(@params['requester'])
      end

      def dept_validation_required?(field)
        @requester_scope && field.field_type.to_sym.eql?(:default_department)
      end

      def validate_requester
        validate_workspace
        return if @params['requester'].blank?
        return unless @params['requester'].match(AccountConstants::EMAIL_VALIDATOR)
        requester = Account.current.associated_users.find_by(email: @params['requester'])
        if requester.nil?
          validate_email_domain_for_workspace
          return
        end
        user_workspace_display_ids = requester.belongs_to_workspace_ids
        errors.add(:requester, I18n.t('answer_bot.validation_messages.invalid_contact_in_workspace')) unless user_workspace_display_ids.include?(fetch_workspace&.display_id)
        errors.add(:requester, I18n.t('ticket.errors.blocked_user_cannot_create_ticket')) if requester.blocked?
      end

      def validate_department
        requester_user = @params['requester'].eql?(User.current.email) ? User.current : Account.current.users.find_by(email: @params['requester'])
        choices_present = requester_user ? requester_user.department_ids.present? : false
        if @department.present?
          errors.add(:department, I18n.t('answer_bot.validation_messages.invalid_department')) if !requester_user || requester_user.department_ids.exclude?(@department.to_i)
        else
          errors.add(:department, I18n.t('answer_bot.validation_messages.required_field')) if choices_present
        end
      end

      def validate_workspace
        workspace = fetch_workspace
        errors.add(:workspace_id, I18n.t('answer_bot.validation_messages.invalid_workspace')) and return if workspace.blank?
        errors.add(:workspace_id, CustomTranslate.by_strategy('validation.inactive_ws')) if workspace.inactive?
        return if User.current.agent?
        errors.add(:requester, I18n.t('answer_bot.validation_messages.invalid_contact_in_workspace')) unless User.current.client.display_id == workspace.display_id
      end

      def valid_json?(string)
        result = JSON.parse(string)
        result.is_a?(Hash) || result.is_a?(Array)
      rescue JSON::ParserError, TypeError
        false
      end

      def parse_json_values
        @params.each do |key, value|
          @params[key] = valid_json?(value) ? JSON.parse(value)['value'] : value
        end
      end

      def sanitize_input_fields(incident_form_field_names, field)
        incident_form_field_names << field.name
      end

      def sanitize_date_fields(incident_form_field_names, field)
        incident_form_field_names << "#{field.name}_date"
        incident_form_field_names << "#{field.name}_time"
      end

      def sanitize_nested_fields(incident_form_field_names, field)
        field.nested_ticket_fields.each { |nested_field| incident_form_field_names << nested_field.name }
      end

      def sanitize_section_fields(incident_form_field_names, field)
        field.picklist_values.find_by(value: @params[field.name]).section&.required_section_fields.each do |section_field|
          if section_field.nested_ticket_fields.present?
            incident_form_field_names << section_field.name
            section_field.nested_ticket_fields.each { |nested_field| incident_form_field_names << nested_field.name }
          else
            incident_form_field_names << section_field.name
          end
        end
      end

      # Check if the requester domain is given for a selected client is already mapped to another client.
      def validate_email_domain_for_workspace
        workspace = fetch_workspace
        return if workspace.blank?
        domain = @params['requester'].split('@').last
        allowed_domains = workspace.email_domains
        return if allowed_domains.include?(domain)
        domain_obj = Account.current.helpdesk_permissible_domains.find_by(domain: domain)
        return unless domain_obj
        errors.add(:requester, CustomTranslate.by_strategy('helpdesk.tickets.email_domain_error'), code: :domain_mapped_to_another_client)
      end

      def fetch_workspace
        @workspace ||= Account.current.workspaces_from_cache_by_display_ids[@params['workspace_id'].to_i] || Workspace.current
      end
    end
  end
end
