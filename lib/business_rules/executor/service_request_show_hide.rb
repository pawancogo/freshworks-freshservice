# frozen_string_literal: true
module BusinessRules::Executor
  # ServiceRequestShowHide exists to compute the fields to be hidden in the readonly view of requested catalog items

  class ServiceRequestShowHide < ServiceRequest
    def initialize(entity, rule_filter, req_item_id, **options)
      @options = options
      eob_context? ? set_instance_vars_for_eob_context : set_instance_vars_for_non_eob_context(entity, req_item_id)
      @required_field_state = {}
      @rule_list = fetch_rules(add_item_id_filter(rule_filter, @entity)).select { |rule| !rule[:validation] }
    end

    def hidden_item_fields
      return {} if @rule_list.empty?
      run_rules
      @required_field_state.each_with_object({}) do |(item_id, field_states), output|
        output[item_id] = []
        field_states.each do |field_name, state|
          output[item_id] << field_name if state[:visible].eql?(false)
        end
      end
    end

    def non_editable_fields
      @required_field_state.each_with_object([]) do |(_, field_states), output|
        field_states.each { |field_name, state| output << field_name if state[:editable].eql?(false) }
      end
    end

    private

    def process_actions(action_list, item_id, reversal = false)
      action_list.each do |action|
        field_names = action['name']
        property = action['property'].to_sym
        field_names.each do |field_name|
          field_hash = item_field_hash(item_id, field_name)

          case property
          when :show
            field_hash[:visible] = true ^ reversal
          when :hide
            field_hash[:visible] = false ^ reversal
          when :enable
            field_hash[:editable] = true ^ reversal
          when :disable
            field_hash[:editable] = false ^ reversal
          end
        end
      end
    end

    def duplicate_entity
      duplicate_entity = @current_entity.dup
      duplicate_entity.id = nil if duplicate_entity.is_a?(Helpdesk::Archived::Ticket)
      req_catalog_item = requested_catalog_item_by_id(@current_entity, @req_item_id)

      duplicate_requested_item = req_catalog_item.dup
      duplicate_requested_item.id = req_catalog_item.id

      duplicate_requested_item.service_request = duplicate_entity # establish reverse relation
      duplicate_entity.requested_catalog_items = [duplicate_requested_item]

      duplicate_entity.id = RequestStore.store[:current_entity].id
      duplicate_entity
    end

    def build_eob_entity
      service_request = Account.current.service_requests.new
      service_request.build_requested_catalog_items(eob_requested_item, @options[:rci_values])

      service_request.requested_catalog_items.each_with_index do |requested_item, index|
        @req_item_id = requested_item.id = index + 1 # assign a dummy requested catalog item id
        requested_item.service_request = service_request # establish reverse relation
      end

      service_request
    end

    def set_instance_vars_for_non_eob_context(entity, req_item_id)
      @current_entity = entity
      RequestStore.store[:current_entity] = @current_entity

      @req_item_id = req_item_id
      @entity = duplicate_entity
    end

    def set_instance_vars_for_eob_context
      @current_entity = @entity = build_eob_entity
      RequestStore.store[:current_entity] = @current_entity
    end

    def eob_requested_item
      Account.current.catalog_items.find(@options[:item_id])
    end

    def current_requested_catalog_item_id
      @req_item_id
    end
  end
end
