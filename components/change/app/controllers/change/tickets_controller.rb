# frozen_string_literal: true
module Change
  class TicketsController < Change::ApplicationController
    include Itil::Permissions
    include GettingStarted::AccountOnboardingConcern

    before_action :check_features, only: :index
    after_action :save_onboarding_progress, only: [:associate], if: -> { can_save_progress? } # this code will be removed soon while we are making the Onboarding Guide as a separate PLG service
    include Itil::LinkModulesConcern

    private

    def scoper
      @parent.list_incidents.visible
    end
    alias_method :associated_scoper, :scoper

    def load_objects
      filter_list? ? load_tickets : @items = load_associated_entities(scoper_association: send("#{filter_name}_scoper"))
      super(@items)
    end

    def load_associated_entities(scoper_association: get_scoper, conditions: {})
      @items = scoper_association.exclude_archived_ws.where(conditions).includes(include_array)
    end

    def associated_tickets_caused_scoper
      @parent.list_incidents_caused.visible
    end

    def archived_scoper
      @parent.archived_tickets.exclude_archived_ws
    end

    def archived_tickets_caused_scoper
      @parent.archived_tickets_caused.exclude_archived_ws
    end

    def load_tickets
      @items = current_account.tickets.permissible(api_current_user).visible.incidents_for_change(@parent.id, module_type, fetch_change_type).includes(:ticket_status)
    end

    def get_scoper
      return associated_tickets_caused_scoper if tickets_caused?
      scoper
    end

    def validate_destroy_params
      link_module_validation = association_validation_class.new({ module_type: module_type })
      render_errors(link_module_validation.errors, link_module_validation.error_options) unless link_module_validation.valid?(action)
    end

    def validate_destroy_action?
      destroy?
    end

    def delegator_destroy_params
      super.tap do |hsh|
        hsh[:module_type] = module_type
      end
    end

    def tickets_caused?
      association_item_type.eql?(Itil::ApiItilConstants::TICKET_CAUSE_TYPE.to_sym)
    end

    def fetch_change_type
      module_type.eql?(:change_cause) ? Itil::ApiItilConstants::LINK_TYPE_CHANGE : Itil::ApiItilConstants::LINK_TYPE_CHANGE_CAUSE
    end

    def association_item_type
      return @association_item_type if defined?(@association_item_type)
      @association_item_type = destroy? ? params[:module_type].to_sym : params[cname][:module_type].to_sym
    end

    def module_type
      return @module_type if defined?(@module_type)
      @module_type = params[Itil::ApiItilConstants::MODULE_TYPE].nil? ? Itil::ApiItilConstants::LINK_TYPE_CHANGE : params[Itil::ApiItilConstants::MODULE_TYPE]
    end

    def association_filter_validation_class
      AssociationFilterValidation
    end

    def association_validation_class
      TicketValidation
    end

    def allowed_filter_params
      super | [Itil::ApiItilConstants::MODULE_TYPE]
    end

    def include_array
      include_options = [:ticket_status, :requester]
      return include_options if archived_filter?
      include_options |= [{ flexifield: {flexifield_def: {flexifield_def_entries: :ticket_field}}}, {workspace: :flexifield_def_entries}, :ticket_states]
      include_options
    end

    def check_features
      return if !archived_filter?
      return if current_account.ticket_archival?
      render_request_error(:require_feature, :forbidden, feature: :ticket_archival)
    end

    def blueprint
      ::Ticket::TicketBlueprint
    end

    def delegator_class
      TicketDelegator
    end

    def filter_associated_view
      archived_filter? ? :archived_associated_tickets : :associated_tickets
    end

    def filter_list_view
      :api_association
    end

    def archived_filter?
      return @archived_filter if defined?(@archived_filter)
      @archived_filter ||= filter_name.eql?(Itil::ApiItilConstants::ARCHIVED) || filter_name.eql?(Itil::ApiItilConstants::ARCHIVED_TICKETS_CAUSED)
    end

    def construct_es_params
      super.tap do |es_params|
        es_params["itil_ticket_#{module_type}_id"] = 0
        es_params["itil_ticket_#{fetch_change_type}_id"] = 0
        es_params.merge!(es_ticket_permissions)
      end
    end

    def esv2_agent_models
      {
        'ticket' => { model: 'Helpdesk::Ticket', associations: [ :ticket_status ] }
      }
    end

    def search_klasses
      Array('Helpdesk::Ticket')
    end

    def search_context
      :incidents_for_change
    end

    def search_permit_params
      super | [Itil::ApiItilConstants::MODULE_TYPE]
    end
  end
end
