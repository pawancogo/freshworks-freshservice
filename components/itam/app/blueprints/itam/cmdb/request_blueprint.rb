# frozen_string_literal: true
module Itam
  module Cmdb
    class RequestBlueprint < ApplicationBlueprint
      REQUESTABLE_ASSOCIATION_MAPPINGS = {
        'Helpdesk::Ticket' => { name: :ticket, blueprint: ::Ticket::TicketBlueprint },
        'Itil::Change' => { name: :change, blueprint: ::Change::ChangeBlueprint },
        'Itil::Problem' => { name: :problem, blueprint: ::Problem::ProblemBlueprint },
        'Itil::Release' => { name: :release, blueprint: ::Release::ReleaseBlueprint }
      }.with_indifferent_access.freeze

      # Reverse mapping: { ticket: 'Helpdesk::Ticket', change: 'Itil::Change', ... }
      REQUESTABLE_TYPES_BY_NAME = REQUESTABLE_ASSOCIATION_MAPPINGS.transform_values { |v| v[:name] }.invert.freeze

      TICKET_REQUESTABLE_TYPES = %w(Helpdesk::Ticket Catalog::RequestedItem).freeze

      view :common_fields do
        field :id, name: :itam_cmdb_request_id
        fields :added_by, :created_at, :updated_at
      end

      view :item_fields do
        fields :item_id, :item_name
        field :item_type_name, name: :category do |obj|
          obj.item_type_name.to_s.singularize.humanize
        end
        field :software_type, if: ->(_name, itam_cmdb_request, _options) { itam_cmdb_request.item_type_name == :softwares }
        include_view :itsm_association_count
      end

      view :itsm_association_count do
        field :associated_tickets_count, if: -> (_field_name, obj, _options) { TICKET_REQUESTABLE_TYPES.include?(obj.requestable_type) } do |obj|
          obj.class.associated_tickets(obj.item_type, obj.item_id).count
        end
        field :associated_problems_count, if: -> (_field_name, obj, _options) { obj.requestable_type == REQUESTABLE_TYPES_BY_NAME[:problem] } do |obj|
          obj.class.associated_problems(obj.item_type, obj.item_id).count
        end
        field :associated_changes_count, if: -> (_field_name, obj, _options) { obj.requestable_type == REQUESTABLE_TYPES_BY_NAME[:change] } do |obj|
          obj.class.associated_changes(obj.item_type, obj.item_id).count
        end
        field :associated_releases_count, if: -> (_field_name, obj, _options) { obj.requestable_type == REQUESTABLE_TYPES_BY_NAME[:release] } do |obj|
          obj.class.associated_releases(obj.item_type, obj.item_id).count
        end
      end

      view :item_association_fields do
        fields :item_user_id, :item_user_name, :item_department_id, :item_department_name, :item_location_id, :item_location_name, :item_agent_id, :item_agent_name, :item_group_id, :item_group_name, :item_impact
      end

      view :requestable_fields do
        fields :requestable_id, :requestable_type
      end

      view :associated_cis do
        include_view :item_association_fields
        include_view :item_fields
        include_view :common_fields
      end

      view :associated_services do
        fields :item_id, :item_name
        include_view :common_fields
      end

      view :associated_services_for_window do
        include_view :associated_services
        field :change_id do |obj|
          obj.requestable_id
        end
        field :change_display_id do |obj, options|
          options[:change_display_id_map]&.dig(obj.requestable_id)
        end
      end

      view :central_skeleton do
        include_view :requestable_fields
        include_view :item_fields
        include_view :common_fields
        excludes :associated_tickets_count, :associated_problems_count, :associated_changes_count, :associated_releases_count
      end

      view :central_associations do
        # Dynamic TCPR Associations using mapping constant
        REQUESTABLE_ASSOCIATION_MAPPINGS.each do |requestable_type, mapping|
          if mapping[:name] == :ticket
            # Handle special case for ticket associations (tickets and catalog items)
            association mapping[:name], blueprint: mapping[:blueprint],
            if: -> (_name, itam_cmdb_request, _options) { TICKET_REQUESTABLE_TYPES.include?(itam_cmdb_request.requestable_type) },
            view: :associated_skeleton do |itam_cmdb_request, options|
              options[:itam_cmdb_request_item_type] = itam_cmdb_request.item_type_name
              itam_cmdb_request.parent_requestable
            end
          else
            # Handle ITIL entities (change, problem, release)
            association mapping[:name], blueprint: mapping[:blueprint],
            if: -> (_name, itam_cmdb_request, _options) { itam_cmdb_request.requestable_type == requestable_type },
            view: :associated_skeleton do |itam_cmdb_request, options|
              options[:itam_cmdb_request_item_type] = itam_cmdb_request.item_type_name
              itam_cmdb_request.requestable
            end
          end
        end

        # Ci/Service Associations
        Itam::Cmdb::Request::ITEM_TYPE.each_key do |item_type|
          field item_type.to_s.singularize, if: -> (_name, itam_cmdb_request, _options) { itam_cmdb_request.item_type_name == item_type } do |itam_cmdb_request|
            render_as_hash(itam_cmdb_request, view: :item_fields)
          end
        end
      end
    end
  end
end
