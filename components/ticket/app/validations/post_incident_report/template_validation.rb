# frozen_string_literal: true

module PostIncidentReport
  class TemplateValidation
    def self.call(params, template, action)
      const_get(action.classify).new(params, template, action)
    end

    class Base < ApiValidation
      def initialize(request_params, template, action)
        super(request_params, template)
        @request_params = request_params
        @template = template
      end
    end

    class Create < ApiValidation
      def initialize(request_params, template = nil, action)
        @action = action
        super(request_params)
      end

      attr_reader :name, :template_data, :attachment, :state, :is_related_incident_enabled
      validate :non_global_it_like_workspace?, if: -> { !Workspace.current.non_global_it_like_template? }
      validate :validate_template_limit
      validates :name, required: true, data_type: { rules: String, allow_nil: false}, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
      validates :state, required: false, custom_inclusion: { in: Helpdesk::PostIncidentReportTemplate.states.values }
      validates :is_related_incident_enabled, data_type: {rules: 'Boolean'}, required: false, allow_nil: false
      validate :template_data_or_attachment_present
      validates :attachment, data_type: { rules: Hash }, hash: {
        id: { data_type: { rules: Integer, allow_nil: false, required: true } },
        ti: { data_type: { rules: String, allow_nil: false, required: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short } },
        channel_name: { data_type: { rules: String, allow_nil: false, required: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short } }
      }, if: -> { attachment.present? }
      validates :template_data, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: Ticket::PostIncidentReport::Constants::MAX_LENGTH_TEXT, minimum: 1, message: :too_long_too_short }

      private

      # checks if either template_data or an attachment is provided while creating template
      def template_data_or_attachment_present
        errors.add(:base, message: :missing_content_html_or_attachment) if template_data.blank? && attachment.blank?
      end

      # Custom validation to ensure the number of templates doesn't exceed the configured limit(25).
      def validate_template_limit
        template_count = Workspace.current.post_incident_report_templates.where(deleted: false).count
        errors.add(:base, message: :limit_reached, count: Ticket::PostIncidentReport::Constants::TEMPLATE_LIMIT) if template_count >= Ticket::PostIncidentReport::Constants::TEMPLATE_LIMIT
      end

      def non_global_it_like_workspace?
        errors.add(:base, message: :require_workspace_feature, feature: :major_incident)
      end
    end

    class Update < Base
      validates :name, required: false, data_type: { rules: String, allow_nil: false}, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }
      validates :template_data, data_type: { rules: String, allow_nil: false }, custom_length: { maximum: Ticket::PostIncidentReport::Constants::MAX_LENGTH_TEXT, minimum: 1, message: :too_long_too_short }
      validates :state, required: false, custom_inclusion: { in: Helpdesk::PostIncidentReportTemplate.states.values }
      validates :is_related_incident_enabled, data_type: {rules: 'Boolean'}, required: false, allow_nil: false
      validate :validate_primary_template, if: -> { template.primary? && state.present? }
      validate :validate_default_template, if: -> { name.present? || template_data.present? }

      private

      attr_reader :name, :template_data, :state, :primary, :template, :is_related_incident_enabled

      def validate_primary_template
        errors.add(:state, :cannot_perform_this_action_template, type: 'primary')
      end

      def validate_default_template
        return unless template.name.eql?(Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME)
        errors.add(:default, :cannot_perform_this_action_template, type: 'default')
      end
    end

    class MarkAsPrimary < Base
      validates :primary, data_type: {rules: 'Boolean'}, required: false, allow_nil: false
      validate :validate_state_template, if: -> { template.state_before_type_cast.zero? }

      private

      attr_reader :primary, :template

      def validate_state_template
        errors.add(:state, :cannot_perform_this_action_template, type: 'inactive')
      end
    end

    class Export < Base
      validates :type, required: false, custom_inclusion: { in: Ticket::PostIncidentReport::Constants::ALLOWED_TEMPLATE_EXPORT_FORMAT }

      private

      attr_reader :type
    end

    class Destroy < Base
      validate :validate_primary_template, if: -> { template.primary? }
      validate :validate_default_template

      private

      attr_reader :primary, :template

      def validate_primary_template
        errors.add(:primary, :cannot_perform_this_action_template, type: 'primary')
      end

      def validate_default_template
        return unless template.name.eql?(Ticket::PostIncidentReport::Constants::DEFAULT_TEMPLATE_NAME)
        errors.add(:default, :cannot_perform_this_action_template, type: 'default')
      end
    end

    class FetchTransformedContent < Base
      validates :token, required: true, data_type: { rules: String, allow_nil: false }

      private

      attr_reader :token
    end
  end
end
