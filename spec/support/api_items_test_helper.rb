module Catalog::ApiItemsTestHelper

    def item_pattern(item)
        {
            service_item: {
                id: item.id,
                name: item.name,
                category_id: item.category_id,
                display_id: item.display_id,
                product_id: item.product_id,
                cost: item.cost_in_dollars,
                cost_visibility: item.cost_visibility,
                delivery_time: item.delivery_time,
                delivery_time_visibility: item.delivery_time_visibility,
                create_child: item.create_child ? item.create_child : false,
                deleted: item.deleted,
                allow_attachments: item.attachment_visibility,
                allow_quantity: item.quantity_visibility,
                description: item.description,
                short_description: item.short_description,
                custom_fields: item.custom_field_as_json_v2,
                child_items: item.fetch_additional_items(User.current, false),
                quantity: item.quantity,
                icon_name: item.icon_name,
                is_bundle: item.package ? item.package : false,
                created_at: item.created_at,
                updated_at: item.updated_at,
                configs: item.configs,
                group_visibility: item.group_visibility,
                agent_group_visibility: item.agent_group_visibility,
                visibility: item.visibility,
                item_type:item.item_type,
                ci_type_id: item.ci_type_id,
                icon_url: item.icon_url,
                workspace_id: item.workspace_id,
                group_visibilities_group_id: item.group_visibilities_group_id,
                agent_group_visibilities_group_id: item.agent_group_visibilities_group_id,
                quantity_visibility: item.quantity_visibility,
                agent_workspace_visibilities_workspace_id: item.agent_workspace_visibilities_workspace_id,
                template_id: item.template_id,
                group_visibilities_item_id: item.group_visibilities_item_id,
                agent_group_visibilities: {group_id: item.agent_group_visibilities},
                agent_workspace_visibilities: {workspace_ids: item.agent_workspace_visibilities},
                desc_un_html: Helpdesk::HtmlSanitizer.plain(item.description),
                device_type_id: item.device_type_id,
                physicalsubtype_id: item.physicalsubtype_id,
                hardware_model_id: item.hardware_model_id,
                software_component_id: item.software_component_id
            }
        }
    end

    def private_item_pattern(item)
      pattern = item_pattern(item)

      pattern[:service_item][:template_id] = item.template_id
      pattern[:service_item][:quantity] = item.quantity
      pattern[:service_item][:cost] = item.cost_in_dollars
      pattern[:service_item][:group_visibilities_group_id] = item.group_visibilities_group_id
      pattern[:service_item][:agent_group_visibilities_group_id] = item.agent_group_visibilities_group_id
      pattern[:service_item][:quantity_visibility] = item.quantity_visibility

      pattern[:service_item][:custom_fields] = item.custom_field_as_json_ember({ translate: true })
      pattern[:service_item][:icon_detail] = item.icon_detail
      pattern[:service_item][:attachment_mandatory] = item.attachment_mandatory
      pattern[:service_item].delete(:child_items)
      pattern[:service_item][:requested_for_map_attr] = item.requested_for.dig('api_config', 'fs_map_attr') if Account.current.api_requested_for_lookup?
      pattern[:service_item][:locations] = item.loaned_item_locations if item.loaned?
      pattern[:service_item][:desc_un_html] = Helpdesk::HtmlSanitizer.plain(item.description)
      pattern[:service_item][:agent_workspace_visibilities_workspace_id] = []
      pattern[:service_item][:group_visibilities_item_id] = []
      pattern[:service_item][:category_name] = item.category_name

      pattern[:service_item][:agent_group_visibilities] ||= {}
      pattern[:service_item][:agent_workspace_visibilities] ||= { workspace_ids: [] }
      pattern[:service_item][:agent_group_visibilities][:group_id] = []
      pattern[:service_item][:agent_workspace_visibilities][:workspace_ids] = []

      pattern
    end

    def private_index_item_pattern(item)
      {
        id: item.id,
        created_at: item.created_at,
        updated_at: item.updated_at,
        name: item.name,
        delivery_time: item.delivery_time,
        display_id: item.display_id,
        category_id: item.category_id,
        product_id: item.product_id,
        cost: item.cost_in_dollars,
        quantity: item.quantity,
        deleted: item.deleted,
        icon_name: item.icon_name,
        group_visibility: item.group_visibility,
        agent_group_visibility: item.agent_group_visibility,
        item_type:item.item_type,
        ci_type_id: item.ci_type_id,
        cost_visibility: item.cost_visibility,
        visibility: item.visibility,
        delivery_time_visibility: item.delivery_time_visibility,
        configs: item.configs,
        allow_attachments: item.attachment_visibility,
        allow_quantity: item.quantity_visibility,
        is_bundle: item.package ? item.package : false,
        create_child: item.create_child ? item.create_child : false,
        short_description: item.short_description,
        icon_detail: item.icon_detail,
        workspace_id: item.workspace_id
      }
    end

    def additional_items_pattern(item)
      {
        id: item.id,
        created_at: item.created_at,
        updated_at: item.updated_at,
        name: item.name,
        delivery_time: item.delivery_time,
        cost: item.cost_in_dollars,
        display_id: item.display_id,
        category_id: item.category_id,
        product_id: item.product_id,
        quantity: item.quantity,
        deleted: item.deleted,
        icon_name: item.icon_name,
        group_visibility: item.group_visibility,
        agent_group_visibility: item.agent_group_visibility,
        item_type:item.item_type,
        ci_type_id: item.ci_type_id,
        visibility: item.visibility,
        cost_visibility: item.cost_visibility,
        icon_detail: item.icon_detail,
        description: item.description,
        mandatory: !item.mandatory.zero?,
        allow_quantity: item.quantity_visibility,
        custom_fields: item.custom_field_as_json_ember,
        workspace_id: item.workspace_id,
        attachment_mandatory: item.attachment_mandatory,
        allow_attachments: item.attachment_visibility
      }
    end

    def additional_items_scoper(item)
      item.additional_items.visible.active.visible_to_user(@agent).includes(:icon)
      .select('catalog_items.*, catalog_additional_items.mandatory as mandatory')
      .order('catalog_additional_items.position, catalog_additional_items.id')
    end

    def category_pattern(category)
        {
            name:category.name,
            created_at:category.created_at,
            id:category.id,
            position:category.position,
            workspace_id: category.workspace_id,
            description:category.description,
            updated_at: category.updated_at
        }
    end

    def private_place_request_pattern(service_request)
      {
        service_request: {
          id: service_request.display_id,
          human_display_id: service_request.human_display_id,
          subject: service_request.subject,
          due_by: service_request.due_by,
          created_at: service_request.created_at,
          deleted: service_request.deleted,
          spam: service_request.spam,
          requester: service_request.requester_summary,
          status: service_request.status_hash,
          priority: service_request.priority_hash,
          state: service_request.ticket_subject_style,
          workspace_id: service_request.workspace_id,
          cc_email: service_request.cc_email,
          fr_escalated: service_request.fr_escalated,
          frDueBy: service_request.frDueBy,
          isescalated: service_request.isescalated,
          group_id: service_request.group_id,
          item_category: service_request.item_category,
          owner_id: service_request.owner_id,
          responder_id: service_request.responder_id,
          source: service_request.source,
          sub_category: service_request.sub_category,
          ticket_type: service_request.ticket_type,
          updated_at: service_request.updated_at,
          predecessor_ticket: nil,
          archived: false,
          status_stop_sla_timer: false
        }
      }
    end

    def create_catalog_requested_item(service_request_id, item_id, is_parent, item_type = Catalog::ItemConstants::ITEM_TYPE[:permanent])
      req_item = @account.catalog_items.find(item_id).requested_items.new(account_id: @account.id, is_parent: 1, stage: 1, quantity: 1)
      req_item.service_request_id = service_request_id
      req_item.item_id = item_id
      req_item.is_parent = is_parent
      req_item.item_type = item_type
      req_item.save!
      req_item
    end

    def create_service_request(options = {})
      service_request = FactoryBot.build(:ticket)
      service_request.ticket_type = "Service Request"
      service_request.requester_id = options[:requester_id] || User.first.id
      service_request.display_id = nil
      service_request.save!
      build_requested_item(service_request, options)
      service_request
    end

  private

  def build_requested_item(ticket, options = {})
    requested_item = FactoryBot.build(:requested_catalog_item,
                                   account_id: @account.id,
                                   service_request_id: ticket.id,
                                   is_parent: true,
                                   item_id: options[:item_id] || @account.catalog_items.first.id,
                                   stage: options[:stage] || 1,
                                   remarks: Faker::Lorem.sentence)
    requested_item.build_requested_item_value
    requested_item.save
    requested_item.reload
  end
end 
