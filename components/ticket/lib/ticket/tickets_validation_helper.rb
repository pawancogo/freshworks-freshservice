class Ticket::TicketsValidationHelper
  class << self
  DROP_FIELDS_EXCEPT_NESTED = %w(custom_dropdown custom_multi_select_dropdown custom_lookup custom_multi_lookup)
  DROP_FIELDS = %w(custom_dropdown custom_multi_select_dropdown custom_lookup custom_multi_lookup nested_field)

    def ticket_type_values( ember_api = false, workspace_id = nil)
      # Open up below line and remove the rest for this function, once we have support for all ticket_types
      # Account.current ? Account.current.ticket_types_from_cache.map(&:value) : []
      # For now we support only creation of "Incident" tickets & Updation of both Incident and SR
      # For now we support creation of Incident, SR and Alert only for ember create private api
      return Ticket::ApiTicketConstants::ESM_TICKET_TYPES if ember_api
      Account.current ? workspace_ticket_type(workspace_id) : []
    end

    def name_mapping(ticket_fields)
    #  ticket_fields.reject(&:default).each_with_object({}) { |ticket_field| ticket_field.nested_ticket_fields.each {|nm| puts nm.field_name } if ticket_field.nested_field? }
      ticket_fields.reject { |f| f.default || f.field_type.eql?('custom_content') }.each_with_object({}) do |ticket_field, hash|
                  hash[ticket_field.name] = ::Ticket::ApiTicketHelper.display_name(ticket_field.name)
                  ticket_field.nested_ticket_fields.each { |nm| hash[nm.field_name] = ::Ticket::ApiTicketHelper.display_name(nm.field_name) } if ticket_field.nested_field?
      end
    end

    def custom_dropdown_fields(delegator)
      delegator.ticket_fields.each_with_object([]) do |ticket_field,arr| 
        if ticket_field.nested_field? || ticket_field.field_type == 'default_category'
          arr.push(ticket_field)
          ticket_field.nested_ticket_fields.each { |nm| arr.push(nm) }
        elsif DROP_FIELDS_EXCEPT_NESTED.include?(ticket_field.field_type)
          arr.push(ticket_field)
        end
      end
    end

    def custom_non_dropdown_fields(delegator)
      delegator.ticket_fields.select { |c| (!c.default && DROP_FIELDS.exclude?(c.field_type)) }
    end

    def custom_decimal_field_names(delegator)
      delegator.ticket_fields.each_with_object([]) do |field, field_names|
        field_names << field.name if !field.default && field.field_type.eql?("custom_decimal")
      end
    end

    def custom_dropdown_field_choices(current_context: Account.current)
      current_context.custom_dropdown_choices_hash
    end

    def custom_multiselect_dropdown_field_choices(current_context: Account.current)
      current_context.custom_multiselect_dropdown_choices_hash
    end

    def section_field_parent_field_mapping
      section_fields = Account.current.section_fields_with_field_values_mapping_cache(exclude_archived: true)
      # Below handling should be removed once cleanup done on stale entries
      section_fields.reject! { |x| x.section.nil? || x.section.ticket_parent_field.nil? }
      # Ex:  {11=>{"ticket_type"=>["Incident", "Lead", "Question"]}, 12=>{"ticket_type"=>["Question"]}, 31=>{"ticket_type"=>["Question"]}}
      parent_field_value_mapping(section_fields).each_with_object({}) do |(k, v), inverse|
        v.each do |e|
          inverse[e] = (inverse[e] || {}).merge(k) { |key, o, n| o + n }
        end
      end
    end

    def parent_field_value_mapping(section_fields)
      # Ex: [[{"ticket_type"=>["Question", "Feature Request"]}, [11, 12, 13]], [{"ticket_type"=>["Problem"]}, [11]]]
      sections_fields_group_by_parent_field_value_mapping(section_fields).map { |parent_grouping, fields| [parent_grouping, fields.map(&:base_field_id)] }
    end

    def sections_fields_group_by_parent_field_value_mapping(section_fields)
      section_fields.group_by { |x| { x.section.ticket_parent_field.name =>  x.section.section_picklist_mappings.map { |y| y.ticket_picklist_value.value } } }
    end

    def custom_nested_field_choices(current_context: Account.current)
      current_context.nested_fields_from_cache.each_with_object({}) do |nf, hash|
        hash[nf.name] = nf.formatted_nested_choices 
      end
    end

    def default_category_field_choices
      { "category"=>
      Account.current.category_picklist_values.includes(:sub_picklist_values).collect do |c|
          [c.value, c.sub_picklist_values.collect{ |c| 
            [c.value, c.item_picklist_values.collect { |c| c.value } ]
          }.to_h]
        end.to_h
      }
    end

    def custom_checkbox_names(ticket_fields)
      ticket_fields.select { |x| x.field_type.to_sym == :custom_checkbox }.map(&:name)
    end

    def nested_fields(current_context: Account.current)
      current_context.nested_fields_from_cache.each_with_object([]) do |nf, nf_arr|
        nf_hash = {level1: nf.name}
        nf.nested_ticket_fields.each { |level_field| nf_hash["level#{level_field.level}".to_sym] = level_field.name }
        nf_arr << nf_hash
      end
    end

    private

    def non_esm_or_it_workspace_ticket_types
      TicketConstants::INC_SR_MI_TYPES
    end

    def workspace_ticket_type(workspace_id)
      workspace_id = workspace_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
      workspace = Workspace.find_by(display_id: workspace_id)
      if workspace
        workspace.it_like_template? ? non_esm_or_it_workspace_ticket_types : [workspace.ticket_types_from_cache.first.value]
      else
        Account.current.esm_cloud_type? ? TicketConstants::ESSENTIAL_TICKET_TYPES : Ticket::ApiTicketConstants::ESM_TICKET_TYPES
      end
    end
  end
end
