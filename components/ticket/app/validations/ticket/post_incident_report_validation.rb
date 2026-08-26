# frozen_string_literal: true

module Ticket
  class PostIncidentReportValidation
    def self.call(params, action, ticket)
      const_get(action.classify).new(params, action, ticket)
    end

    class Create < ApiValidation
      def initialize(request_params, action, ticket)
        @action = action
        @ticket = ticket
        @params = request_params
        super(request_params, ticket)
      end

      validates :subject, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
      validates :subject, required: true, if: :create?
      validates :content_html, data_type: { rules: String, allow_nil: false }
      validates :content_html, required: true, if: :create?
      validates :is_related_incident_enabled, data_type: {rules: 'Boolean'}, required: true, allow_nil: false, if: -> { create? }
      validates :post_incident_report_template_id, data_type: { rules: Integer, required: true, allow_nil: false }, if: -> { create? }
      validate :validate_post_incident_report_template, if: -> { create? && post_incident_report_template_id.present? }
      validate :validate_mi_type
      validate :pir_present?, if: :create?

      private

      attr_accessor :content_html, :subject, :action, :ticket, :post_incident_report_template_id, :is_related_incident_enabled

      def validate_mi_type
        errors.add(
          :ticket_type,
          :invalid_pir_action,
          message: 'invalid_pir_action', code: 'invalid_pir_action', action: action, ticket_type: ticket.ticket_type
        ) unless ticket.major_incident?
      end

      def validate_post_incident_report_template
        errors.add(
          :post_incident_report_template_id,
          :invalid_id,
          message: 'invalid_id', code: 'invalid_id', id: post_incident_report_template_id
        ) if ticket.workspace.post_incident_report_templates.find_by(id: post_incident_report_template_id, state: :active).blank?
      end

      def pir_present?
        errors.add(:ticket_id, :"has already been taken") if ticket.post_incident_report
      end

      def create?
        action.eql? 'create'
      end
    end

    class Update < Create
      validates :state, custom_inclusion: { in: ->(_) { Helpdesk::PostIncidentReport.states.values } }
      validate :validate_approval_mechanism_rules, if: -> { approval_mechanism_enabled? && state_changed? }

      private

      attr_accessor :state

      def approval_mechanism_enabled?
        # Use existing config endpoint logic
        config = get_pir_config
        config.dig(:approvals, :mandatory) == true
      end

      def get_pir_config
        # Same pattern as PostIncidentReportsConfigController#load_config_object
        config_obj = ::Config.find_by(
          config_type: ::Config::TYPES[:post_incident_reports],
          workspace_id: ticket.workspace_id
        )
        config_obj&.config || {}
      end

      def validate_approval_mechanism_rules
        case validation_scenario
        when :draft_to_published_with_content_and_state
          errors.add(:base, 'Content and state cannot be updated together when approval is mandated')
        when :draft_to_published_state_only
          validate_approval_chain_status
          # Other scenarios pass validation
        end
      end

      def validation_scenario
        if draft_to_published? && content_changed? && state_changed?
          :draft_to_published_with_content_and_state
        elsif draft_to_published? && !content_changed? && state_changed?
          :draft_to_published_state_only
        else
          :other
        end
      end

      def draft_to_published?
        state.to_i == Helpdesk::PostIncidentReport.states[:published]
      end

      def content_changed?
        content_fields = %w[subject content_html is_related_incident_enabled]
        content_fields.any? { |field| @params.key?(field) }
      end

      def state_changed?
        @params.key?('state')
      end

      def validate_approval_chain_status
        # Read approval_status from the PIR record itself (not from params)
        current_pir = ticket.post_incident_report

        return if current_pir.nil? || current_pir.approval_approved?
        errors.add(:approval_status, 'Approval chain should be in approved status to publish')

      end
    end

    class Export < ApiValidation
      def initialize(request_params, action, ticket)
        super(request_params, ticket)
      end

      attr_accessor :type
      validates :type, required: true, custom_inclusion: { in: Ticket::PostIncidentReport::Constants::ALLOWED_EXPORT_FORMAT }
    end
  end
end
