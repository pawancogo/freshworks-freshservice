# frozen_string_literal: true

module ServiceBot
  module Services
    class RaiseIncident
      attr_reader :params, :incident_ticket, :errors, :validator
      MAX_ATTACHMENT_SIZE_BYTES = 40.megabytes

      # IMPORTANT:: This service is not supported for incident forms which have
      # 1. Dynamic Sections
      # Example params::
      #  payload =
      #   { :requester=>"fsuser@testimap.onmicrosoft.com",
      #     :subject=>"VPN Access",
      #     :description=>"Pls provide VPN Access",
      #     :group=>"18",
      #     :agent=>"1",
      #     :checkbox_2=>"true",
      #     :number_2=>"65",
      #     :time_2_date=>"2020-09-24",
      #     :time_2_time=>"00:00",
      #     :decimal_2=>"57.86",
      #     :dd_2=>"Second Choice"
      #     :category=>"Hardware",       # default dependent_field
      #     :sub_category=>"Computer",
      #     :item_category=>"Mac",
      #     :level1_1=>"category 1",     # custom dependent_field
      #     :level2_1=>"subcategory 2"
      #     :level3_1=>"item 1"
      #   }

      def initialize(payload:, channel: :ms_teams, freddy_feedback: {})
        @validator = ServiceBot::Validators::RaiseIncidentValidation.new(payload, User.current.customer?, true, channel)
        @channel = channel
        @freddy_feedback = freddy_feedback
      end

      def execute
        @params = @validator.sanitize_fields_param
        construct_incident
      end

      def user_can_access_ticket?
        incident_ticket && (incident_ticket.accessible_in_helpdesk?(User.current) || incident_ticket.requester_id == User.current.id)
      end

      def valid?
        validator.valid?
      end

      def all_errors
        return validator.errors if validator.errors.present?
        @incident_ticket.errors
      end

      private

      def construct_incident
        construct_ticket_attributes
        return if @errors.present?
        begin
          @incident_ticket = Account.current.tickets.new(@ticket_attributes)
          ::ServiceBot::AttachmentAssociator.associate(limited_attachment_ids, model: @incident_ticket) if Account.current.mee_multi_modal_support?
          @incident_ticket.save_ticket!
        rescue => e
          @errors = true
          Rails.logger.error("Error while incident ticket creation msg: [#{e.message}], account: [#{Account.current.id}], channel: [#{@channel}]")
          false
        end
      end

      # Requester, Subject, Description are root fields and are directly included in template. Source should be 'MS Teams' and is not visible in form.
      def construct_ticket_attributes
        @ticket_attributes = root_ticket_attributes
        incident_fields.each do |field|
          construct_attribute_for(field)
          nested_field_attributes(field)
          section_field_attributes(field)
        end
      end

      def incident_fields
        ServiceBot::IncidentFields.new(skipped_fields: skipped_fields, channel: @channel).call
      end

      def skipped_fields
        [:default_requester, :default_subject, :default_description, :default_source]
      end

      def construct_attribute_for(field)
        field.is_default_field? ? @ticket_attributes.merge!(default_field_attribute(field)) : @ticket_attributes[:custom_field].merge!(custom_field_attribute(field))
      end

      def root_ticket_attributes
        {
          email: @params[:requester],
          subject: @params[:subject].to_s.first(255),
          ticket_body_attributes: {description_html: description_html},
          source: TicketConstants::SOURCE_KEYS_BY_TOKEN[@channel],
          custom_field: {},
          freddy_trace_id: @freddy_feedback[:trace_id],
          is_helpful: @freddy_feedback[:is_helpful],
          event_source: ServiceBot::EVENT_SOURCE[@channel],
          conversation_id: @freddy_feedback[:conversation_id],
          workspace_id: @params[:workspace_id] || WorkspaceStrategies::Helpers::ServiceBot.fetch('fallback_workspace_id')
        }
      end

      # regex gsub(/>\+/, '>&#43;') used to parse the '+' in textile markup language
      def description_html
        text = @params[:description].to_s.dup.force_encoding('UTF-8').encode('UTF-8', invalid: :replace, undef: :replace, replace: '')
        sanitized = text.gsub(/\n[ ]?/, '<br/>')
        Helpdesk::HtmlSanitizer.clean(sanitized)
      end

      def default_field_attribute(field)
        case field.field_type.to_sym
        when :default_agent
          {responder_id: @params[field.name.to_sym]}
        when :default_group
          {group_id: @params[field.name.to_sym]}
        when :default_department
          {department_id_value: @params[field.name.to_sym]}
        else
          {field.name.to_sym => @params[field.name.to_sym]}
        end
      end

      def custom_field_attribute(field)
        case field.field_type.to_sym
        when :custom_checkbox
          value = @params[field.name.to_sym].eql?('true') ? '1' : '0'
          {field.name.to_sym => value}
        when :custom_date
          { "#{field.name}_date" => @params["#{field.name}_date".to_sym],
            "#{field.name}_time" => @params["#{field.name}_time".to_sym]}
        when :custom_text
          # :nocov:
          {field.name.to_sym => @params[field.name.to_sym].first(255)}
          # :nocov:
        else
          {field.name.to_sym => @params[field.name.to_sym]}
        end
      end

      def nested_field_attributes(field)
        return if field.nested_ticket_fields.blank?
        field.nested_ticket_fields.each { |nested_field| construct_attribute_for(nested_field) }
      end

      def section_field_attributes(field)
        return unless field.has_section?
        field.picklist_values.find_by(value: @params[field.name]).section&.required_section_fields.each do |section_field|
          if section_field.nested_ticket_fields.present?
            construct_attribute_for(section_field)
            section_field.nested_ticket_fields.each { |nested_field| construct_attribute_for(nested_field) }
          else
            construct_attribute_for(section_field)
          end
        end
      end

      def limited_attachment_ids
        ServiceBot::AttachmentAssociator.limited_attachment_ids(@params[:attachments])
      end
    end
  end
end
