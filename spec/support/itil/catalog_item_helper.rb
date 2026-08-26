module Catalog::ItemHelper
	require 'uuidtools'
  include LookupFields::Constants

FIELD_TYPES = [:custom_text, :custom_dropdown, :custom_big_number, :custom_decimal, :custom_paragraph, :custom_date_time, :custom_checkbox, :nested_field, :custom_static_rich_text]

def create_service_category(ref_id = nil, **opts)
	category = FactoryBot.build(:itil_catalog_category)
	category.name = opts[:name] if opts[:name]
	category.ref_id = ref_id if ref_id
	category.account_id = opts[:account_id] || @account.id
	category.workspace_id = opts[:workspace_id] if opts[:workspace_id]
	category.save!
	category
end
def create_child_service_category(ref_id = nil, **opts)
	category = FactoryBot.build(:itil_catalog_category)
	category.name = opts[:name] if opts[:name]
	category.ref_id = ref_id if ref_id
	category.account_id = opts[:account_id] || @account.id
	category.workspace_id = opts[:workspace_id] if opts[:workspace_id]
	category.ancestry = opts[:parent_id] if opts[:parent_id]
	category.visibility = opts[:visibility] if opts[:visibility]
	category.save!
	category
end
def build_request_item_with_attachments(status = Ticket::TicketField::TicketStatus::OPEN)
	service_category = Account.current.catalog_categories.first
	@service_request = create_ticket({subject: 'Test ticket for collab Service Request', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, status: Ticket::TicketField::TicketStatus::OPEN, ticket_type: 'Service Request'})
	@doc_fixture_path = 'spec/fixtures/files/tables.docx'
	catalog_item = create_service_item(service_category.id, {workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID,  attachment_visibility: true, configs: {"attachment_mandatory":true}})
	@catalog_requested_item = create_catalog_requested_item(@service_request.id, catalog_item.id, 1)
	@attachment = create_attachment_for_request_item('attachments', @doc_fixture_path, catalog_item)
	@catalog_requested_item.attachments << @attachment
end

def create_attachment_for_request_item(attachment_type, fixture_path, item)
	@attachment_file = fixture_file_upload(fixture_path, 'text/plain', :binary)
	attachment = Account.current.safe_send(attachment_type).build({content: @attachment_file})
	attachment.content_file_size = Faker::Number.number(digits: 3)
	attachment.skip_virus_detection = true
	attachment.attachable_id = item.id
	attachment.attachable_type = 'Catalog::RequestedItem'
	attachment.save
	attachment
end

def create_service_dummy_item_form(category_id, options = {})
	item = FactoryBot.build(:itil_catalog_item)
	item.category_id = category_id
	item.name = options[:name] if options[:name]
	item.item_type = options[:item_type] if options[:item_type]
	item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	item.product_id = options[:product_id] if options[:product_id]
	item.visibility = options[:visibility] if options[:visibility]
	item.group_visibility = options[:group_visibility] if options[:group_visibility]
	item.requester_group_visibilities = options[:requester_group_visibilities] if options[:requester_group_visibilities]
	item.agent_group_visibility = options[:agent_group_visibility] if options[:agent_group_visibility]
	item.agent_group_visibilities = options[:agent_group_visibilities] if options[:agent_group_visibilities]
	item.applicable_to_workspace_ids = options[:applicable_to_workspace_ids] if options[:applicable_to_workspace_ids]
	item.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
	item.save!
	item[:display_id] = item.id
	item.save!
	item
end

 def create_item_will_all_configs(account_id, options = {})
  item = FactoryBot.build(:itil_catalog_item)
  item.account_id = account_id
  item.category_id = options[:category_id]
  item.name = options[:name] if options[:name]
  item.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
  item.icon_attributes = { content: fixture_file_upload('index.jpeg', 'image/jpeg'), account_id: current_account.id }
  fields = []
  fields << build_dynamic_one_section_data
  fields << get_field({type: :nested_field, label: Faker::Lorem.sentence(word_count: 3), required: options[:required], visible_in_portal: options[:visible_in_portal]})
  fields += build_lookup_field_data({ with_conditions: true, type: :custom_multi_lookup })
  item.icon.skip_virus_detection = true
  item.fields = fields
  item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	item.product_id = options[:product_id] if options[:product_id]
	item.visibility = options[:visibility] if options[:visibility]
	item.item_type = options[:item_type] if options[:item_type]
  item.save!
  item[:display_id] = item.id
  item.save!
  item
 end

def create_service_item(category_id, options = {})
	item = FactoryBot.build(:itil_catalog_item)
	item.category_id = category_id
	item.name = options[:name] if options[:name]
	item.item_type = options[:item_type] if options[:item_type]
	item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	item.product_id = options[:product_id] if options[:product_id]
	item.visibility = options[:visibility] if options[:visibility]
	item.attachment_visibility = options[:attachment_visibility] if options[:attachment_visibility]
	item.attachment_mandatory = options[:attachment_mandatory] if options[:attachment_mandatory]
	item.group_visibility = options[:group_visibility] if options[:group_visibility]
	item.requester_group_visibilities = options[:requester_group_visibilities] if options[:requester_group_visibilities]
	item.agent_group_visibility = options[:agent_group_visibility] if options[:agent_group_visibility]
	item.agent_group_visibilities = options[:agent_group_visibilities] if options[:agent_group_visibilities]
	item.agent_workspace_visibilities = options[:agent_workspace_visibilities] if options[:agent_workspace_visibilities]
	item.requested_for = options[:requested_for] if options[:requested_for]
	item.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
	item.template_id = options[:template_id] if options[:template_id]
	item.cost_visibility = options[:cost_visibility] if options[:cost_visibility]
	item.cost = options[:cost] if options[:cost]
	item.device_type_id = options[:device_type_id] if options[:device_type_id]
	item.physicalsubtype_id = options[:physicalsubtype_id] if options[:physicalsubtype_id]
	item.hardware_model_id = options[:hardware_model_id] if options[:hardware_model_id]
	item.software_component_id = options[:software_component_id] if options[:software_component_id]
	item.applicable_to_workspace_ids = options[:applicable_to_workspace_ids] if options[:applicable_to_workspace_ids]
	item.has_checklist = options[:has_checklist] if options.key?(:has_checklist)
	item.save!
	item[:display_id] = item.id
	item.configs = options[:configs] if options[:configs]
	item.save!
	item

end

def create_service_item_with_additional_items(category_id, create_child = false, child_item_category_id = nil, options = {})
	item1 = FactoryBot.build(:itil_catalog_item)
	item1.category_id = child_item_category_id || category_id
	item1.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
	item1.save!
	item1[:display_id] = item1.id
	item1.save!
	item2 = FactoryBot.build(:itil_catalog_item)
	item2.category_id = child_item_category_id || category_id
	item2.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
	item2.save!
	item2[:display_id] = item2.id
	item2.save!
	item3 = FactoryBot.build(:itil_catalog_item)
	item3.category_id = category_id
	item3.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
	item3.item_mappings_attributes = {item1.id.to_s => {"additional_item_id" => item1.id.to_s, "mandatory" => true}, 
		item2.id.to_s => {"additional_item_id" => item2.id.to_s}}
	item3.create_child = create_child
	item3.package = true
	item3.save!
	item3[:display_id] = item3.id
	item3.save!
	item3
end

	def make_item_as_bundle_item(parent_item, bundle_item, mandatory = false)
		parent_item.item_mappings_attributes = {
			bundle_item.id.to_s => {
				"additional_item_id" => bundle_item.id.to_s,
				"mandatory" => mandatory || false
			}
		}
		parent_item.tap do |pi|
			pi.package = true
			pi.save!
		end
	end

  def create_bundle_item(category_id, options = {})
    item = create_service_item(category_id, options)
    child_item = options[:child_item] || create_service_item(category_id)
    item.item_mappings_attributes = { child_item.id => {"additional_item_id": child_item.id, "mandatory": true} }
    item.create_child = options[:create_child] || false
    item.package = true
    item.save!
    item
  end

  def create_service_item_with_n_additional_items(options = {})
    options = options.reverse_merge(child_count: 2, shuffle_position: false,
                                    create_child: false)
    additional_items_hash = {}
    position_arr = (1..options[:child_count]).to_a
    position_arr.shuffle! if options[:shuffle_position]
    for i in 1..options[:child_count] do
      child = FactoryBot.build(:itil_catalog_item)
      child.category_id = options[:category_id]
      child.save!
      additional_items_hash[child.id.to_s] = {"additional_item_id": child.id.to_s, "position": position_arr[i]}
    end
    parent = FactoryBot.build(:itil_catalog_item)
    parent.category_id = options[:category_id]
    parent.item_mappings_attributes = additional_items_hash
    parent.create_child = options[:create_child]
    parent.package = true
    parent.save!
    parent
  end

def create_service_item_with_dynamic_section(category_id, options = {})
	item = FactoryBot.build(:itil_catalog_item)
	item.category_id = category_id
	item.item_type = options[:item_type] if options[:item_type]
	item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	item.product_id = options[:product_id] if options[:product_id]
	item.fields = [build_dynamic_section_data(options)]
	item.save!
	item
end

  def create_service_item_with_dynamic_section_for_first_choice(category_id, options = {})
    item = FactoryBot.build(:itil_catalog_item)
    item.category_id = category_id
    item.item_type = options[:item_type] if options[:item_type]
    item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
    item.product_id = options[:product_id] if options[:product_id]
    item.fields = [build_dynamic_section_data_for_first_choice(options, item.name.parameterize.underscore)]
    item.save!
    item
  end

def create_service_item_with_one_dynamic_section(category_id, options = {})
	item = FactoryBot.build(:itil_catalog_item)
	item.category_id = category_id
	item.item_type = options[:item_type] if options[:item_type]
	item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	item.product_id = options[:product_id] if options[:product_id]
	item.fields = [build_dynamic_one_section_data(options)]
	item.save!
	item
end

def create_service_item_with_dummy_dynamic_section(category_id, options = {})
	item = FactoryBot.build(:itil_catalog_item)
	item.category_id = category_id
	item.item_type = options[:item_type] if options[:item_type]
	item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	item.product_id = options[:product_id] if options[:product_id]
	item.fields = [build_dynamic_dummy_sec_data_with_no_sec_field(options)]
	item.save!
	item
end

def create_si_with_ds_with_2_choices_with_cb_fields(category_id, options = {})
	item = FactoryBot.build(:itil_catalog_item)
	item.category_id = category_id
	item.item_type = options[:item_type] if options[:item_type]
	item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	item.product_id = options[:product_id] if options[:product_id]
	dynamic_dd = get_field(
		{
			label: "dropdown_dynamic",
			type: :custom_dropdown,
			generate_id: :true,
			required: options[:required],
			visible_in_portal: options[:visible_in_portal],
			name: "dropdown_dynamic",
		})
	dynamic_dd[:field_options][:isSection] = true
	dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
	dynamic_dd[:choices].pop
	cb_counter = 0
	dynamic_dd[:choices].each do |ch|
		field_ids = []
		2.times do
			cb_counter += 1
			f = get_field(
				{
					label: "checkbox_#{cb_counter}",
					name: "checkbox_#{cb_counter}",
					type: :custom_checkbox,
					generate_id: :true,
					required: options[:required],
					visible_in_portal: options[:visible_in_portal]
				})
			dynamic_dd[:fields] << f
			field_ids << f[:id]
		end
		ch[:dependent_ids] = { field: field_ids }
		dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
	end
	dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
	item.fields = [dynamic_dd]
	item.save!
	item
end

def create_service_item_with_all_dynamic_section_fields(category_id, options = {})
	item = FactoryBot.build(:itil_catalog_item)
	field_name = item.name.parameterize.underscore
	item.category_id = category_id
	item.quantity_visibility = options[:quantity_visibility] if options[:quantity_visibility]
	if options[:cost_visibility]
		item.cost_visibility = options[:cost_visibility]
    item.cost = Faker::Number.number(digits: 4)
	end
	item.item_type = options[:item_type] if options[:item_type]
	item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	item.product_id = options[:product_id] if options[:product_id]
	item.fields = [build_dynamic_section_data_with_all_fields(options, field_name)]
	item.save!
	item
end

	def build_sr_with_item(item)
		sr_display_id = create_service_request(item_id: item.id)
		sr = get_ticket(sr_display_id)
		[sr_display_id, sr.requested_catalog_items.last]
	end

def create_service_item_with_lookup_fields(category_id, options = {})
  item = FactoryBot.build(:itil_catalog_item)
  item.category_id = category_id
  item.item_type = options[:item_type] if options[:item_type]
  item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
  item.product_id = options[:product_id] if options[:product_id]
  item.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
  item.fields = build_lookup_field_data(options)
  item.save!
  item
end

	def create_service_item_with_invalid_lookup_fields_conditions(category_id, options = {})
		item = create_service_item(category_id, options)
		lookup_field = get_field({type: :custom_lookup_bigint, generate_id: :true})
		lookup_field[:field_options]['data_source'] = DATA_SOURCES_BY_TOKEN[:requesters].to_s
		lookup_field[:field_options]['link'] = '/lookup'
		lookup_field[:field_options]['conditions'] = "#{Faker::Lorem.characters(number: 30)}"
		item.fields = [lookup_field]
		item.save!
		item
	end

  def appened_lookup_field(item, department_condition)
		lookup_field = create_valid_lookup_field_with_conditions(department_condition: department_condition)
		item.fields.empty? ? item.fields = [lookup_field] : item.fields << lookup_field
		item.save!
		lookup_field[:id]
	end

  def create_valid_lookup_field_with_conditions(department_condition: DEFAULT_DEPARTMENT_ID, action: 'create', lookup_field_id: nil)
		lookup_field = get_field({type: :custom_lookup_bigint, generate_id: :true, action: action})
		lookup_field[:id] = lookup_field_id if lookup_field_id
		lookup_field[:field_options][:data_source] = DATA_SOURCES_BY_TOKEN[:requesters].to_s
		lookup_field[:field_options][:link] = '/lookup'
		lookup_field[:field_options][:conditions] = "[{\"name\":\"department_id\",\"operator\":\"is\",\"value\":\"#{department_condition}\"}]"
		lookup_field
	end

	def create_valid_lookup_field_with_conditions_hash(department_condition: DEFAULT_DEPARTMENT_ID, lookup_field_id: nil)
		lookup_field = get_field({type: :custom_lookup_bigint, generate_id: :true, action: 'create'})
		lookup_field[:id] = lookup_field_id if lookup_field_id
		lookup_field[:field_options][:data_source] = DATA_SOURCES_BY_TOKEN[:requesters].to_s
		lookup_field[:field_options][:link] = '/lookup'
		lookup_field[:field_options][:conditions] = "{\"agent\":[{\"name\":\"department_id\",\"operator\":\"is\",\"value\":\"#{department_condition}\"}],\"requester\":[{\"name\":\"department_id\",\"operator\":\"is\",\"value\":\"#{department_condition}\"}]}"
		lookup_field
	end

	def create_itam_lookup_field(operator:, condition_name:, department_condition: DEFAULT_DEPARTMENT_ID, lookup_field_id: nil)
		lookup_field = get_field(type: :custom_lookup_bigint, generate_id: true, action: 'create')
		lookup_field[:id] = lookup_field_id if lookup_field_id
		lookup_field[:field_options][:data_source] = ITAM_DATA_SOURCES_BY_TOKEN[:itam_assets].to_s
		lookup_field[:field_options][:link] = '/lookup'

		lookup_field[:field_options][:conditions] = {
			agent: [
				{ name: condition_name, operator: operator, value: department_condition.to_s }
			],
			requester: [
				{ name: condition_name, operator: operator, value: department_condition.to_s }
			]
		}.to_json

		lookup_field
	end

	def create_itam_lookup_field_with_valid_conditions_hash(department_condition: DEFAULT_DEPARTMENT_ID, operator: 'is', lookup_field_id: nil)
		create_itam_lookup_field(
			operator: operator,
			condition_name: 'department_id',
			department_condition: department_condition,
			lookup_field_id: lookup_field_id
		)
	end

	def create_itam_lookup_field_with_invalid_conditions_hash(department_condition: DEFAULT_DEPARTMENT_ID, lookup_field_id: nil)
		create_itam_lookup_field(
			operator: 'is',
			condition_name: "physical_subtype_id",
			department_condition: department_condition,
			lookup_field_id: lookup_field_id
		)
	end

def create_service_item_with_requester_lookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field(:requesters, options)
	item.save!
	item
end
def create_service_item_with_agent_lookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field(:agents, options) 
	item.save!
	item
end
def create_service_item_with_assets_lookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field(:assets, options) 
	item.save!
	item
end

	def build_itam_lookup_field_in_hash(datasource, options = {})
		item_fields = []
		type = options&.dig(:type) || :custom_lookup_bigint
		lookup_field = get_field({ type: type, generate_id: :true, required: options[:required] })
		lookup_field[:field_options]['data_source'] = ITAM_DATA_SOURCES_BY_TOKEN[datasource].to_s
		lookup_field[:field_options]['link'] = '/lookup'
		lookup_field[:field_options]['conditions'] = "{}"
		item_fields << lookup_field
		item_fields
	end

	def create_service_item_with_itam_assets_lookup_fields(category_id, options = {})
		item = create_service_item(category_id, options)
		item.fields = build_itam_lookup_field_in_hash(:itam_assets, options)
		item.save!
		item
	end
	def create_service_item_with_itam_assets_multilookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_itam_lookup_field_in_hash(:itam_assets, { type: :custom_multi_lookup } )
	item.save!
	item
	end

	def create_service_item_with_both_assets_and_itam_assets_lookup_fields(category_id, options = {})
		item = create_service_item(category_id, options)
		item.fields = build_itam_lookup_field_in_hash(:itam_assets, options)
		item.fields = build_lookup_field_in_hash(:assets, options)
		item_fields = []
		field = create_itam_lookup_field(
			operator: 'is',
			condition_name: 'department_id',
			department_condition: '1',
			lookup_field_id: nil
		)
		item_fields << field
		item.fields =  item_fields
		item.save!
		item
	end
def create_service_item_with_assets_lookup_fields_in_hash(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field_in_hash(:assets, options)
	item.save!
	item
end
def create_service_item_with_all_users_lookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field(:all_users, options) 
	item.save!
	item
end
def create_service_item_with_departments_lookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field(:departments, options) 
	item.save!
	item
end
def create_service_item_with_location_lookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field(:locations, options)
	item.save!
	item
end
def create_service_item_with_vendor_lookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field(:vendors, options)
	item.save!
	item
end
def create_service_item_with_bo_lookup_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_bo_lookup_field(item, :bo, options)
	item.save!
	item
end

def get_ds_req_item_data(field)
	req_data = {}
	req_data[field.name] = field.choices.sample.value
	dependent_ids = field.fetch_opted_choice(req_data[field.name])
	dependent_ids.each do |f_id|
		fld = field.fetch_sec_field_by_id(f_id)
		next unless fld.present?
		if fld.field_type == :nested_field
			req_data.merge(get_nested_field_data(fld))
		else
			req_data[fld.name] = fetch_random_field_values(fld)
		end
	end
	req_data
end

def create_service_item_with_custom_fields(category_id, options = {})
  item = create_service_item(category_id, options)
  label = options[:label_value]
  item.fields = [get_field({type: :custom_number, label: label[0], required: options[:required], visible_in_portal: options[:visible_in_portal]}),
  get_field({type: :custom_decimal, label: label[1], required: options[:required], visible_in_portal: options[:visible_in_portal]}),
  get_field({type: :custom_checkbox, label: label[2], required: options[:required], visible_in_portal: options[:visible_in_portal]})]
  item.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
  item.save!
  item
end

def create_service_item_with_custom_number_field(category_id, options = {})
  item = create_service_item(category_id)
  item.fields = [get_field({ type: :custom_big_number, label: options[:label], required: options[:required], visible_in_portal: options[:visible_in_portal], displayed_to_approver: options[:displayed_to_approver] })]
  item.save!
  item
end

def create_service_item_with_custom_text_field(category_id, options = {})
	item = create_service_item(category_id)
	item.fields = [get_field({ type: :custom_text, label: options[:label], required: options[:required], visible_in_portal: options[:visible_in_portal], displayed_to_approver: options[:displayed_to_approver] })]
	item.save!
	item
end

def remove_edit_access(field)
	field.field_options['requester_can_edit'] = false
end

def create_service_item_with_custom_date_time_field(category_id, options = {})
	item = create_service_item(category_id)
	item.fields = [get_field({type: :custom_date_time, generate_id: :true, required: false})]
	item.save!
	item
end

def create_service_item_with_custom_date_only_field(category_id, options = {})
	item = create_service_item(category_id)
	item.fields = [get_field({type: :custom_date_time, generate_id: :true, required: false, date_only: true})]
	item.save!
  item
end

def create_service_item_with_custom_nested_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	label = options[:label_value] || Faker::Lorem.sentence(word_count: 3)
	item.fields = [get_field({type: :nested_field, label: label, required: options[:required], visible_in_portal: options[:visible_in_portal], level0_field_name: options[:level0_field_name], level1_field_name: options[:level1_field_name], level2_field_name: options[:level2_field_name] })]
	item.save!
	item
end
def create_service_item_with_custom_dropdown_fields(category_id, options = {})
	item = create_service_item(category_id, options)
	label = options[:label_value] || Faker::Lorem.sentence(word_count: 3)
	item.fields = [get_field({type: :custom_dropdown, label: label, required: options[:required], choices: options[:choices], visible_in_portal: options[:visible_in_portal]})]
	item.save!
	item
end
def create_service_item_with_custom_dropdown_field_and_content_field(category_id, options = {})
	item = create_service_item(category_id)
	dropdown_label = options[:label_value] || Faker::Lorem.sentence(word_count: 3)
	content_field_label = options[:label_value] || Faker::Lorem.sentence(word_count: 3)
	item.fields = [
		get_field({type: :custom_dropdown, label: dropdown_label, required: options[:required], visible_in_portal: options[:visible_in_portal]}),
		get_field({type: :custom_static_rich_text, label: content_field_label, required: options[:required], visible_in_portal: options[:visible_in_portal]})
	]
	item.save!
	item
end

def create_service_item_with_content_field(category_id, options = {})
	item = create_service_item(category_id)
	item.fields = [
		get_field({type: :custom_static_rich_text, label: options[:label_value] || Faker::Lorem.sentence(word_count: 3), required: options[:required], visible_in_portal: options[:visible_in_portal]})
	]
	item.save!
	item
end

def create_service_item_with_rte_field(category_id, options = {})
	item = create_service_item(category_id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], workspace_id: Workspace.primary_workspace_display_id, applicable_to_workspace_ids: [Workspace.primary_workspace_display_id])
	item.fields = [
		get_field({type: :custom_rich_text, label: options[:label_value] || ::Faker::Lorem.sentence(word_count: 3), required: options[:required] || false})
	]
	item.save!
	item
end

def create_service_item_with_attachment_field(category_id, options = {})
	item = create_service_item(category_id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], workspace_id: Workspace.primary_workspace_display_id, applicable_to_workspace_ids: [Workspace.primary_workspace_display_id], attachment_visibility: options[:attachment_visibility] || false)
	item.fields = [
		get_field({type: :custom_attachment, label: options[:label_value] || ::Faker::Lorem.sentence(word_count: 3), max_attachment_limit: options[:max_attachment_limit] || 1, allowed_file_types: options[:allowed_file_types] || '[]', required: options[:required] || false})
	]
	item.save!
	item
end

def create_service_item_with_formula_field(category_id, options = {})
	item = create_service_item(category_id)
	item.fields = [
		get_field({type: :custom_text, formula: true, label: options[:label_value] || ::Faker::Lorem.sentence(word_count: 3)})
	]
	item.save!
	item
end

def create_service_item_with_custom_date_formula_field(category_id, options = {})
	item = create_service_item(category_id)
	item.fields = [
		get_field({type: :custom_date_time, formula: true, generate_id: true, date_only: options[:date_only], label: options[:label_value] || ::Faker::Lorem.sentence(word_count: 3)})
	]
	item.save!
	item
end

def create_service_item_with_custom_date_only_formula_field(category_id, options = {})
	create_service_item_with_custom_date_formula_field(category_id, options.merge(date_only: true))
end

def create_service_item_with_referenced_formula_field(category_id, options = {})
	item = create_service_item(category_id)
	custom_field = get_field({type: :custom_text, label: 'Referenced Field'})
	item.fields = [custom_field]
	item.save!

	# Add formula field that references the custom field
	# Use field name without account_id suffix (e.g., cf_referenced_field instead of cf_referenced_field_1)
	# This matches real-world usage where expressions don't include account_id suffix
	field_name = item.flat_fields.find { |f| !f.formula_field? }.name
	custom_field_name = field_name.delete_suffix("_#{Account.current.id}")
	formula_field = get_field({
		type: :custom_text,
		formula: true,
		expression: "concat('Value: ', '{{#{custom_field_name}}}')",
		label: 'Formula Field'
	})
	item.fields = item.fields.as_json + [formula_field]
	item.save!
	item
end

def create_service_item_with_two_level_nested_fields(category_id, options = {})
	item = create_service_item(category_id)
	item.fields = [
		get_field({ type: :nested_field_two, level0_field_name: options[:level0_field_name], level1_field_name: options[:level1_field_name] })
	]
	item.save!
	item
end

def create_service_item_with_multiselect_dropdown_field(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = [ get_field({ type: :custom_multi_select_dropdown, label: options[:label], choices: options[:choices]}) ]
  if options && options[:liquidate_subject]
    field_display_name = item.fields.first.name.split('_')[0..-2].join('_')
    item.subject = "Request for {{requested_for}} : {{item.name}}: {{custom_field.#{field_display_name}}}"
  end
	item.save!
	item
end

	def create_service_item_with_non_mandate_multiselect_dropdown_field(category_id, options = {})
		item = create_service_item(category_id, options)
		item.fields = [ get_field({ type: :custom_multi_select_dropdown, label: options[:label], required: options[:required], choices: options[:choices]}) ]
		if options && options[:liquidate_subject]
			field_display_name = item.fields.first.name.split('_')[0..-2].join('_')
			item.subject = "Request for {{requested_for}} : {{item.name}}: {{custom_field.#{field_display_name}}}"
		end
		item.save!
		item
	end

 def create_multi_select_bundle_item(category_id, options = {})
    item = create_service_item(category_id, options)
    multiselect_name = Faker::Lorem.sentence(word_count: 3)
    ms_options = field_choices(3)
    child_item = create_service_item_with_multiselect_dropdown_field(category_id, {label: multiselect_name, choices: ms_options})
    item.item_mappings_attributes = { child_item.id => {"additional_item_id": child_item.id, "mandatory": true} }
    item.fields = [ get_field({ type: :custom_multi_select_dropdown, label: multiselect_name, choices: ms_options}) ]
    item.create_child = true
    item.package = true
    item.save!
    item
  end

def create_service_item_with_multiselect_lookup_field(category_id, options = {})
	item = create_service_item(category_id, options)
	item.fields = build_lookup_field_data( { type: :custom_multi_lookup } )
	item.save!
	item
end

  def add_custom_fields_to_item(item)
    custom_fields = [get_field({type: :custom_url, generate_id: :true, required: false}), get_field({type: :custom_date_time, generate_id: :true, required: false}), get_field({type: :custom_dropdown, generate_id: :true, required: false}), get_field({type: :custom_text, generate_id: :true, required: false}), get_field({type: :custom_big_number, generate_id: :true, required: false}), get_field({type: :custom_decimal, generate_id: :true, required: false}), get_field({type: :custom_paragraph, generate_id: :true, required: false}), get_field({type: :custom_checkbox, generate_id: :true, required: false})]
    item.fields.empty? ? item.fields = custom_fields : item.fields << custom_fields
    item.save!
    item
	end

	def create_service_item_with_custom_paragraph(category_id, options={})
		item = create_service_item(category_id)
		label = options[:label_value] || Faker::Lorem.sentence(word_count: 3)
		item.fields = [get_field({type: :custom_paragraph, label: label, required: options[:required], visible_in_portal: options[:visible_in_portal]})]
		item.save!
		item
	end

	def create_service_item_with_all_custom_fields(category_id, options = {})
		item = create_service_item(category_id, options)
		field_name = item.name.parameterize.underscore
		lookup_fields = build_lookup_field(:locations, options)
		custom_fields = [build_dynamic_section_data_for_first_choice(options, field_name), lookup_fields[0], get_field({type: :nested_field}), get_field({ label: "cs_#{field_name}_multi_select", type: :custom_multi_select_dropdown, choices: options[:choices]}), get_field({label: "cs_#{field_name}_url", type: :custom_url, generate_id: :true, required: false}), get_field({label: "cs_#{field_name}_date_time", type: :custom_date_time, generate_id: :true, required: false, date_only: true}), get_field({label: "cs_#{field_name}_dropdown", type: :custom_dropdown, generate_id: :true, required: false, choices: options[:choices]}), get_field({label: "cs_#{field_name}_text", type: :custom_text, generate_id: :true, required: false}), get_field({label: "cs_#{field_name}_number", type: :custom_big_number, generate_id: :true, required: false}), get_field({label: "cs_#{field_name}_decimal", type: :custom_decimal, generate_id: :true, required: false}), get_field({label: "cs_#{field_name}_para", type: :custom_paragraph, generate_id: :true, required: false}), get_field({label: "cs_#{field_name}_checkbox", type: :custom_checkbox, generate_id: :true, required: false})]
		item.fields.empty? ? item.fields = custom_fields : item.fields << custom_fields
		item.save!
		item
	end

	def get_ds_req_item_data_param(field)
		req_data = {}
		req_data[field.api_name] = field.choices.sample.value
		dependent_ids = field.fetch_opted_choice(req_data[field.api_name])
		dependent_ids.each do |f_id|
			fld = field.fetch_sec_field_by_id(f_id)
			next unless fld.present?
			if fld.field_type == :nested_field
				req_data.merge(get_nested_field_data_param(fld))
			else
				req_data[fld.api_name] = fetch_random_field_values(fld)
			end
		end
		req_data
	end

	def get_nested_field_data_param field
		data = {field.api_name => "category 1"}
		nf_name = field.nested_fields.map{|nested_field| nested_field.api_name(true)}
		data[nf_name.first] = "subcategory 1"
		data[nf_name.last] = "item 1"
		data
	end
	def create_service_item_with_lookup_fields_condition_hash(category_id, options = {})
	  item = FactoryBot.build(:itil_catalog_item)
	  item.category_id = category_id
	  item.item_type = options[:item_type] if options[:item_type]
	  item.ci_type_id = options[:ci_type_id] if options[:ci_type_id]
	  item.product_id = options[:product_id] if options[:product_id]
	  item.fields = build_lookup_field_data_hash_condition(options)
	  item.save!
	  item
	end

def get_nested_field_data field
	data = {field.name => "category 1"}
	nf_name = field.nested_fields.map(&:name)
	data[nf_name.first] = "subcategory 1"
	data[nf_name.last] = "item 1"
	data
end

def get_multiselect_drodpown_data_param(field)
	req_data = {}
	req_data[field.api_name] = field.choices.sample(2).map(&:value)
	req_data
end

def get_multiselect_lookup_field_data_param(fields)
	req_data = {}
    fields.each do |field|
    	association = LookupFields::Constants::ACCOUNT_ASSOCIATIONS[LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[field.data_source]]
        req_data[field.api_name] = field.data_source.eql?(3) ? @account.send(association).where('helpdesk_agent = 1').sample(2).map(&:id) : @account.send(association).sample(2).map(&:id)
    end
    req_data
end

def fetch_random_field_values(field)
	case field.field_type.to_sym
	when :custom_dropdown
		field.choices.sample.value
	when :custom_text
		Faker::Lorem.sentence(word_count: 3)
	when :custom_number
		1234
	when :custom_decimal
		123.45
	when :custom_paragraph
		Faker::Lorem.sentence(word_count: 3)
	when :custom_date
		Time.zone.now.round
	when :custom_checkbox
		[true,false].sample
	end
end

def create_catalog_requested_item(service_request_id, item_id, is_parent, item_type = Catalog::ItemConstants::ITEM_TYPE[:permanent], quantity: 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested])
	req_item = @account.catalog_items.find(item_id).requested_items.new(account_id: @account.id, is_parent: 1, stage: stage, quantity: quantity)
	req_item.service_request_id = service_request_id
	req_item.item_id = item_id
	req_item.is_parent = is_parent
  req_item.item_type = item_type
	req_item.from_date = (Time.zone.today + 1)
	req_item.to_date = (Time.zone.today + 2)
	req_item.save!
	req_item
end

def create_service_request(options = {})
	service_request = FactoryBot.build(:ticket) 
	service_request.ticket_type = "Service Request"
	service_request.requester_id = options[:requester_id] || User.first.id
	service_request.display_id = nil
	service_request.status = options[:status] if options[:status]
	service_request.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
	service_request.save!
	service_request
end

def requested_item_value(item, service_request)
	field = get_field({type: :custom_text, generate_id: :true})
	item.fields = [field]
	item.save!

	create_catalog_requested_item_with_text_value(item, service_request)
end

	def create_catalog_requested_item_with_text_value(item, service_request)
		req_item = create_catalog_requested_item(service_request.id, item.id, 1)
		req_item_value = req_item.build_requested_item_value
		req_item_value.requested_item_id = req_item.id
		req_item_value.string_ri_01 = 'Existing Text'
		req_item_value.save!
		req_item
	end

def requested_item_para_value(item, service_request)
	para_field = get_field({type: :custom_paragraph, generate_id: :true})
	item.fields = [para_field]
	item.save!

	req_item = create_catalog_requested_item(service_request.id, item.id, 1)
	req_item_value = req_item.build_requested_item_value
	req_item_value.requested_item_id = req_item.id
	req_item_value.text_ri_01 = "Existing Paragraph"
	req_item_value.save!
	req_item
end

def create_itil_schedule(status = "#{Helpdesk::TicketStatus::DEFAULT_STATUSES[:running] || Helpdesk::TicketStatus::DEFAULT_STATUSES[:on_hold]}")
	schedule = FactoryBot.build(:itil_schedule)
	schedule.status = status
	schedule.user_id = User.current.id
	schedule.frequency = 3
	schedule.next_schedule_time = rand(1.year.to_i).seconds.from_now.strftime("%m/%d/%y %H:%M:%S")
	schedule.is_recurring = 0
	schedule.build_period(schedule_data: { on_date: "#{rand(1..29)}", one_time_schedule_date: "#{Time.zone.today.strftime('%Y/%m/%d %H:%M:%S')}", hour: "#{rand(1..23)}", min: "#{rand(1..59)}", start_date: "#{Time.zone.today.strftime('%m/%d/%y')}", schedule_ends: "#{Itil::ScheduleConstants::SCHEDULE_ENDS_TYPE_KEYS_BY_TOKEN[:ends_on]}" }, schedule_ends_on: "", max_no_of_occurrences: "")
	schedule.build_handler(handler_data: { helpdesk_ticket: { email: @account.user_emails.first.email, requester_id: "", subject: Faker::Lorem.sentence(word_count: 3), ticket_type: "Incident", source: "#{Helpdesk::Ticket::SOURCE_KEYS_BY_TOKEN[:portal]}", status: Helpdesk::TicketStatus::DEFAULT_STATUSES.keys.sample, priority: "#{Helpdesk::Ticket::PRIORITY_KEYS_BY_TOKEN.values.sample}", group_id: "", responder_id: "", department_id: "", cmdb_requests_attributes: { item_ids: "" } }, cc_emails: "" }, description_html: "<p>#{Faker::Lorem.paragraph(sentence_count: 3)}</p>")
	schedule.workspace_id = Workspace.current&.display_id || Workspace.primary_workspace&.display_id
	schedule.save!
	schedule
end

def build_dynamic_section_data_with_ms(options = {})
	dynamic_dd = get_field({type: :custom_dropdown, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
	dynamic_dd[:field_options][:isSection] = true
	dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
	dynamic_dd[:choices].each do |ch|
		field_ids = []
		(Catalog::ItemFormField::MULTISELECT_FIELD_LIMIT + 1).times do
			f = get_field({ type: :custom_multi_lookup, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
			dynamic_dd[:fields] << f
			field_ids << f[:id]
		 end
		 ch[:dependent_ids] = { field: field_ids }
		 dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
	end
	dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
	dynamic_dd
end

def build_dynamic_section_data_with_ms_and_cf(options = {})
  dynamic_dd = get_field({type: :custom_dropdown, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
  dynamic_dd[:field_options][:isSection] = true
  dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
  ch = dynamic_dd[:choices].first
  field_ids = []
  [:custom_text, :custom_multi_lookup].each do |field_type|
    f = get_field({ label: options[:label_name], type: field_type, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
	dynamic_dd[:fields] << f
	field_ids << f[:id]
  end
  ch[:dependent_ids] = { field: field_ids }
  dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
  dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
  dynamic_dd
end

def build_dynamic_section_data(options = {})
	dynamic_dd = get_field({type: :custom_dropdown, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
	dynamic_dd[:field_options][:isSection] = true
	dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
	dynamic_dd[:choices].each do |ch|
		field_ids = []
		2.times { 
			f = get_field({ type: options[:section_field_type] || FIELD_TYPES.sample, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
			dynamic_dd[:fields] << f
			field_ids << f[:id]
		 }
		 ch[:dependent_ids] = {:field => field_ids }
		 dynamic_dd[:field_options][:section_info] << { :sectionFields => field_ids, :sectionChoices => [ch[:value]] }
	end
	dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
	dynamic_dd
end

def build_lookup_dynamic_section_data(options = {})
	dynamic_dd = get_field({type: :custom_dropdown, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
	dynamic_dd[:field_options][:isSection] = true
	dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
	dynamic_dd[:choices].each do |ch|
		field_ids = []
		f = build_lookup_field(options[:section_lookup] || :locations).first
		dynamic_dd[:fields] << f
		field_ids << f[:id]
		ch[:dependent_ids] = {field: field_ids }
		dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
	end
	dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
	dynamic_dd
end

def build_dynamic_one_section_data(options = {})
	dynamic_dd = get_field({type: :custom_dropdown, generate_id: :true, required: false, visible_in_portal: options[:visible_in_portal]})
	dynamic_dd[:field_options][:isSection] = true
	dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
	dynamic_dd[:choices].each do |ch|
	   	field_ids = []
	   	2.times do
			f = get_field({ type: :custom_text, generate_id: :true, required: false, visible_in_portal: options[:visible_in_portal]})
			dynamic_dd[:fields] << f
			field_ids << f[:id]
		end
		 ch[:dependent_ids] = {field: field_ids }
		 dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
	end
	dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
	dynamic_dd
end

def build_dynamic_dummy_sec_data_with_no_sec_field(options = {})
	dynamic_dd = get_field({type: :custom_dropdown, generate_id: :true, required: false, visible_in_portal: options[:visible_in_portal]})
	dynamic_dd[:field_options][:isSection] = true
	dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
	dynamic_dd[:choices].each do |ch|
	   	field_ids = [1, 2]
		 ch[:dependent_ids] = {field: field_ids }
		 dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
	end
	dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
	dynamic_dd
end

def build_dynamic_section_data_for_first_choice(options = {}, field_name)
	dynamic_dd = get_field({label: "cs_#{field_name}_dynamic", type: :custom_dropdown, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
	dynamic_dd[:field_options][:isSection] = true
	dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
	ch = dynamic_dd[:choices].first
	field_ids = []
	[:custom_text, :custom_date_time, :nested_field].each do |field_type|
		f = get_field({ type: field_type, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
		dynamic_dd[:fields] << f
		field_ids << f[:id]
	end
	ch[:dependent_ids] = { field: field_ids }
	dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
	dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
	dynamic_dd
end

def build_dynamic_section_data_with_all_fields(options = {}, field_name)
	dynamic_dd = get_field({label: "cs_#{field_name}_dynamic", type: :custom_dropdown, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
	dynamic_dd[:field_options][:isSection] = true
	dynamic_dd[:field_options][:section_info], dynamic_dd[:fields] = [], []
	dynamic_dd[:choices].each do |ch|
		field_ids = []
		FIELD_TYPES.each do |field_type|
			if field_type == :custom_date_time
				f = get_field({ type: field_type, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal], date_only: true})
			else
				f = get_field({ type: field_type, generate_id: :true, required: options[:required], visible_in_portal: options[:visible_in_portal]})
			end
			dynamic_dd[:fields] << f
			field_ids << f[:id]
		end
		lookup_fields = build_lookup_field(:locations, options)
		dynamic_dd[:fields] << lookup_fields[0]
		field_ids << lookup_fields[0][:id]
		multi_lookup_fields = build_lookup_field( :locations, { type: :custom_multi_lookup, required: options[:required] } )
		dynamic_dd[:fields] << multi_lookup_fields[0]
		field_ids << multi_lookup_fields[0][:id]
		ch[:dependent_ids] = { field: field_ids }
		dynamic_dd[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [ch[:value]] }
	end
	dynamic_dd[:field_options][:section_info] = dynamic_dd[:field_options][:section_info].to_json
	dynamic_dd
end

def build_lookup_field_data options ={}
  lookup_fields = []
  options[:type] = options&.dig(:type) || :custom_lookup_bigint
  DATA_SOURCES.each do |datasource|
    # datasource example: [id, datasource, filters_supported, datasource_class, account_association]
		next if datasource[0].in?(ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES)
    lookup_field = get_field({ type: options[:type], generate_id: :true })
    lookup_field[:field_options]['data_source'] = datasource[0].to_s
    lookup_field[:field_options]['link'] = '/lookup'
    lookup_field[:field_options]['conditions'] = "[]"
    if datasource[2].present? && options[:with_conditions]
      lookup_field[:field_options]['conditions'] = "["
      datasource[2].each do |filter|
				next if options.dig(:exclude_filters, datasource[0])&.include?(filter)
        # filters_supported example: [:department_id, :location_id, :ci_type_id]
        value = options[filter] || @account.send(FILTER_TABLES[filter]).sample.id
        lookup_field[:field_options]['conditions'] << "{\"name\":\"#{filter}\",\"operator\":\"is\",\"value\":\"#{value}\"},"
      end
      lookup_field[:field_options]['conditions'].chop! << "]"
    end
	lookup_fields << lookup_field
	end
  lookup_fields
end

  def build_lookup_field_data_hash_condition(options = {})
	lookup_fields = []
	options[:type] = options&.dig(:type) || :custom_lookup_bigint
	DATA_SOURCES.each do |datasource|
	  # datasource example: [id, datasource, filters_supported, datasource_class, account_association]
		next if datasource[0].in?(ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES)
	  lookup_field = get_field({ type: options[:type], generate_id: :true })
	  lookup_field[:field_options]['data_source'] = datasource[0].to_s
	  lookup_field[:field_options]['link'] = '/lookup'
	  conditions = "[]"
	  if datasource[2].present? && options[:with_conditions]
		conditions = "["
		datasource[2].each do |filter|
		  # filters_supported example: [:department_id, :location_id, :ci_type_id]
		  value = options[filter] || @account.send(FILTER_TABLES[filter]).sample.id
		  conditions << "{\"name\":\"#{filter}\",\"operator\":\"is\",\"value\":\"#{value}\"},"
		end
		conditions.chop! << "]"
	  end
	  lookup_field[:field_options]['conditions'] = "{\"agent\":#{conditions},\"requester\":#{conditions}}"
	  lookup_fields << lookup_field
	end
	lookup_fields
  end

def build_lookup_field(datasource, options = {})
	item_fields = []
	type = options&.dig(:type) || :custom_lookup_bigint
	lookup_field = get_field({ type: type, generate_id: :true, required: options[:required], label: options[:label] })
	datasource_filter = DATA_SOURCE_FILTERS[datasource]
	lookup_field[:field_options]['data_source'] = DATA_SOURCES_BY_TOKEN[datasource].to_s 
	lookup_field[:field_options]['link'] = '/lookup'
	lookup_field[:field_options]['conditions'] = "[]"
	if options.present?
		lookup_field[:field_options]['conditions'] = "["
		datasource_filter.each do |filter|
			# filters_supported example: [:department_id, :location_id, :ci_type_id]
			next unless options[filter]
			value = options[filter]
			lookup_field[:field_options]['conditions'] << "{\"name\":\"#{filter}\",\"operator\":\"is\",\"value\":\"#{value}\"},"
		end
		lookup_field[:field_options]['conditions'].chop! << "]"
	end
	item_fields << lookup_field
	item_fields
end

def build_lookup_field_in_hash(datasource, options = {})
	item_fields = []
	type = options&.dig(:type) || :custom_lookup_bigint
	lookup_field = get_field({ type: type, generate_id: :true, required: options[:required] })
	lookup_field[:field_options]['data_source'] = DATA_SOURCES_BY_TOKEN[datasource].to_s
	lookup_field[:field_options]['link'] = '/lookup'
	lookup_field[:field_options]['conditions'] = "{}"
	item_fields << lookup_field
	item_fields
end

def build_bo_lookup_field(item, datasource, options = {})
	item_fields = []
	lookup_field = get_field({type: :custom_lookup_bigint, generate_id: :true})
	lookup_field[:field_options]['data_source'] = "bo_#{options[:bo_id] || 1}"
	lookup_field[:field_options]['link'] = '/lookup'
	lookup_field[:field_options]['conditions'] = "[]"
	lookup_field[:field_options]['bo_id'] = options[:bo_id] || 1
	conditions = "[]"
	if options[:bo_id].present?
	  look_up_field_mapping = LookupFieldMapping.new
	  look_up_field_mapping.data_source = 0
	  look_up_field_mapping.bo_id = options[:bo_id]
	  look_up_field_mapping.item_id = item.id
	  look_up_field_mapping.column_id = 2
	  look_up_field_mapping.data_type = 1
	  look_up_field_mapping.module_id = 1
	  look_up_field_mapping.save!
	end
	if datasource[2].present? && options[:with_conditions]
	  conditions = "["
	  datasource[2].each do |filter|
		value = options[filter] || @account.send(FILTER_TABLES[filter]).sample.id
		conditions << "{\"name\":\"#{filter}\",\"operator\":\"is\",\"value\":\"#{value}\"},"
	  end
	  conditions.chop! << "]"
	end
	lookup_field[:field_options]['conditions'] = "{\"agent\":#{conditions},\"requester\":#{conditions}}"
	item_fields << lookup_field
	item_fields
end

def get_field_template(options)
	hsh = {
		 label: options[:label] || Faker::Lorem.word + " " + UUIDTools::UUID.random_create.to_s,
		 custom: options[:custom] || true,
		 placeholder: options[:formula] ? "" : Faker::Lorem.sentence(word_count: 2),
		 required: options[:required].nil? ? true : options[:required],
		 visible: true,
		 id: options[:generate_id] ? generate_form_id : nil,
		 choices: options[:choices] || [],
		 action: options[:action] || "create",
		 type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[options[:type] || :custom_text],
		 fields: options[:fields] || [],
		 position: options[:position],
		 name: options[:name] || nil
	}
	hsh[:field_options] = { "visible_in_portal" => options[:visible_in_portal].boolean? ? options[:visible_in_portal].to_s : "true" }
	hsh[:field_options][:displayed_to_requester] = options[:visible_in_portal].boolean? ? options[:visible_in_portal].to_s : "true"
	hsh[:field_options][:requester_can_edit] = options[:visible_in_portal].boolean? ? options[:visible_in_portal].to_s : "true"
	hsh[:field_options]["date_only"] = options[:date_only] if options[:date_only]
	hsh[:field_options][:dependent] = "true" if options[:dependent_dropdown]
	hsh[:field_options][:content_name] = Faker::Lorem.characters(number: 30) if options[:type] == :custom_static_rich_text
	hsh[:field_options][:displayed_to_approver] = options[:displayed_to_approver].boolean? ? options[:displayed_to_approver].to_s : "true"
	hsh[:field_options][:prepopulation_value] = options[:prepopulation_value] if	options[:prepopulation_value].present?
	hsh[:field_options][:max_attachment_limit] = options[:max_attachment_limit] if options[:max_attachment_limit].present?
	hsh[:field_options][:allowed_file_types] = options[:allowed_file_types] || []
	# Add formula field support
	if options[:formula]
		hsh[:field_options][:formula] = "true"
		hsh[:field_options][:expr] = options[:expression] || "concat('Hello ', '{{name}}')"
		hsh[:field_options][:help_text] = options[:help_text] # Can be nil, but key must exist
		hsh[:required] = false unless options.key?(:required)
	end
	hsh
end

def get_field options ={}
	case options[:type]
	when :nested_field
		# options[:dependent_dropdown] = true
		# options[:type] = :custom_dropdown
		# get_field_template(options)
		nested_field_three_level(options)
	when :nested_field_two
		# options[:dependent_dropdown] = true
		# options[:type] = :custom_dropdown
		# get_field_template(options)
		nested_field_two_level(options)
	when :custom_dropdown, :custom_multi_select_dropdown
		options[:choices] = options[:choices] || field_choices(3)
		get_field_template(options)
	when :section_dynamic_field
		build_dynamic_section_data_for_first_choice('test')
	when :custom_date_only
	else 
		get_field_template(options)
	end

end

def field_choices value
	Array.new(value) do |indx|
		# Position prefix: Faker can repeat 2-word sentences, which fails duplicate-choice validation.
		{
			value: "#{indx + 1}. #{Faker::Lorem.sentence(word_count: 2)}",
			position: indx + 1
		}
	end
end

def frame_cf_params(service_item)
    cf_hash = service_item.fields.each_with_object({}) do |field, resp|
      if field.type_as_token == 'multi_select_dropdown'
        resp.merge!(get_multiselect_drodpown_data_param(field))
      elsif field.type_as_token == 'lookup_bigint'
        resp.merge!({ field.api_name => @account.requesters.first.id })
      elsif field.type_as_token == 'url'
        resp.merge!({ field.api_name => 'https://test.com' })
      elsif field.type_as_token == 'dependent_selects'
        h = field.formatted_nested_choices
        if h.present?
          cat = h.keys.sample
          sub_hash = h[cat]
          nfs = field.nested_fields.to_a
          eligible = sub_hash.select { |_sub, items| items.is_a?(Array) && items.any? }
          sub, items = eligible.any? ? eligible.to_a.sample : sub_hash.first
          resp.merge!({ field.api_name => cat })
          resp.merge!({ nfs[0].api_name => sub }) if sub && nfs[0]
          resp.merge!({ nfs[1].api_name => items.sample }) if nfs.size > 1 && items.is_a?(Array) && items.any?
        else
          resp.merge!({ field.api_name => field.choices.sample.value })
          field.nested_fields.each { |nf| resp.merge!({ nf.api_name => nf.choices.sample.value }) }
        end
      else
        resp.merge!({ field.api_name => fetch_random_field_values(field) })
      end
    end
    cf_hash.deep_symbolize_keys
  end

def nested_field_three_level(options = {})
	level0_field_name = options[:level0_field_name] || Faker::Lorem.word + " " + UUIDTools::UUID.random_create.to_s
	level1_field_name = options[:level1_field_name] || Faker::Lorem.word + " " + UUIDTools::UUID.random_create.to_s
	level2_field_name = options[:level2_field_name] || Faker::Lorem.word + " " + UUIDTools::UUID.random_create.to_s
	{"label": level0_field_name,
	 "custom"=>true,
	 "placeholder"=>"",
	 "required" => options[:required] || false,
	 "field_options" => {"visible_in_portal" => "true", "displayed_to_requester" => "true", "requester_can_edit" => "true", "dependent" => "true"},
	 "visible"=>true,
	 "required_for_closure" => options[:required] || false,
	 "id"=>nil,
	 "choices"=>
	  [{"value"=>"category 1", "id"=>"category 1_0", "position"=>1, "level"=>0, "dependent_ids"=>{"choice"=>["subcategory 1_1", "subcategory 2_4", "subcategory 3_7"]}},
	   {"value"=>"category 2", "id"=>"category 2_8", "position"=>9, "level"=>0, "dependent_ids"=>{"choice"=>["subcategory 1_9"]}}],
	 "action"=>"create",
	 "type"=>1003,
	 "fields"=>
	  [{"label": level1_field_name,
	    "custom"=>true,
	    "placeholder"=>"",
	    "required" => options[:required] || false,
	    "field_options" => {"visible_in_portal" => "true", "displayed_to_requester" => "true", "requester_can_edit" => "true", "dependent" => "true"},
	    "visible"=>true,
	    "required_for_closure" => options[:required] || false,
	    "id"=>nil,
	    "choices"=>
	     [{ "value" => "subcategory 1", "id" => "subcategory 1_1", "position" => 2, "level" => 1, "dependent_ids" => { "choice" => ["item 1_2", "item 2_3", 562] }},
	      {"value"=>"subcategory 2", "id"=>"subcategory 2_4", "position"=>5, "level"=>1, "dependent_ids"=>{"choice"=>["item 1_5", "item 2_6"]}},
	      {"value"=>"subcategory 3", "id"=>"subcategory 3_7", "position"=>8, "level"=>1, "dependent_ids"=>{"choice"=>[]}},
	      {"value"=>"subcategory 1", "id"=>"subcategory 1_9", "position"=>10, "level"=>1, "dependent_ids"=>{"choice"=>["item 1_10", "item 2_11"]}}],
	    "levels"=>[],
	    "action"=>"create",
	    "type"=>1003,
	    "fields"=>
	     [{"label": level2_field_name,
	       "custom"=>true,
	       "placeholder"=>"",
	       "required" => options[:required] || false,
	       "field_options" => {"visible_in_portal" => "true", "displayed_to_requester" => "true", "requester_can_edit" => "true", "dependent" => "true"},
	       "visible"=>true,
	       "required_for_closure" => options[:required] || false,
	       "id"=>nil,
	       "choices"=>
	        [{"value"=>"item 1", "id"=>"item 1_2", "position"=>3, "level"=>2, "dependent_ids"=>{"choice"=>[]}},
	         {"value"=>"item 2", "id"=>"item 2_3", "position"=>4, "level"=>2, "dependent_ids"=>{"choice"=>[]}},
	         { "value" => "item 3", "id" => "item 3_3", "dataTempId" => 562, "position" => 4, "level" => 2, "dependent_ids" => { "choice" => [] }},
	         {"value"=>"item 1", "id"=>"item 1_5", "position"=>6, "level"=>2, "dependent_ids"=>{"choice"=>[]}},
	         {"value"=>"item 2", "id"=>"item 2_6", "position"=>7, "level"=>2, "dependent_ids"=>{"choice"=>[]}},
	         {"value"=>"item 1", "id"=>"item 1_10", "position"=>11, "level"=>2, "dependent_ids"=>{"choice"=>[]}},
	         {"value"=>"item 2", "id"=>"item 2_11", "position"=>12, "level"=>2, "dependent_ids"=>{"choice"=>[]}}],
	       "levels"=>[],
	       "action"=>"create",
	       "type"=>1003,
	       "fields"=>[]}]}]
	   }
end

def nested_field_two_level(options = {})
	level0_field_name = options[:level0_field_name] || Faker::Lorem.word + " " + UUIDTools::UUID.random_create.to_s
	level1_field_name = options[:level1_field_name] || Faker::Lorem.word + " " + UUIDTools::UUID.random_create.to_s
	{ "label": level0_field_name,
		"custom": true,
		"placeholder": "",
		"required": false,
		"field_options": { "visible_in_portal": "true", "displayed_to_requester" => "true", "requester_can_edit" => "true", "dependent": "true" },
		"visible": true,
		"required_for_closure": false,
		"id": nil,
		"choices":
			[{ "value": "category 1", "id": "category 1_0", "position": 1, "level": 0, "dependent_ids": { "choice": ["subcategory 1_1", "subcategory 2_2", "subcategory 3_3"] } },
			 { "value": "category 2", "id": "category 2_4", "position": 5, "level": 0, "dependent_ids": { "choice": ["subcategory 1_5"] } }],
		"action": "create",
		"type": 1003,
		"fields":
			[{ "label": level1_field_name,
				 "custom": true,
				 "placeholder": "",
				 "required": false,
				 "field_options": { "visible_in_portal": "true", "displayed_to_requester" => "true", "requester_can_edit" => "true", "dependent": "true" },
				 "visible": true,
				 "required_for_closure": false,
				 "id": nil,
				 "choices":
					 [{ "value": "subcategory 1", "id": "subcategory 1_1", "dataTempId" => 4541, "position": 2, "level": 1 },
						{ "value": "subcategory 2", "id": "subcategory 2_2", "dataTempId" => 4542, "position": 3, "level": 1 },
						{ "value": "subcategory 3", "id": "subcategory 3_3", "dataTempId" => 4543, "position": 4, "level": 1 },
						{ "value": "subcategory 1", "id": "subcategory 1_5", "dataTempId" => 4544, "position": 6, "level": 1 }],
				 "levels": [],
				 "action": "create",
				 "type": 1003,
				 "fields": [] }]
	}
end

def modify_nested_field_two_level_to_three_level (nested_field, level2_field_name = Faker::Lorem.word)
	return nested_field unless nested_field && nested_field["fields"] && nested_field["fields"][0]
	nested_field["fields"][0]["fields"] = [{ "label": level2_field_name,
																					 "custom": true,
																					 "placeholder": "",
																					 "required": false,
																					 "field_options": { "visible_in_portal": "true", "displayed_to_requester" => "true", "requester_can_edit" => "true", "dependent": "true" },
																					 "visible": true,
																					 "required_for_closure": false,
																					 "id": nil,
																					 "choices":
																						 [{ "value": "item 1", "id": "item 1_2", "position": 3, "level": 2, "dependent_ids": { "choice": [] } },
																							{ "value": "item 2", "id": "item 2_3", "position": 4, "level": 2, "dependent_ids": { "choice": [] } },
																							{ "value": "item 1", "id": "item 1_5", "position": 6, "level": 2, "dependent_ids": { "choice": [] } },
																							{ "value": "item 2", "id": "item 2_6", "position": 7, "level": 2, "dependent_ids": { "choice": [] } },
																							{ "value": "item 1", "id": "item 1_10", "position": 11, "level": 2, "dependent_ids": { "choice": [] } },
																							{ "value": "item 2", "id": "item 2_11", "position": 12, "level": 2, "dependent_ids": { "choice": [] } }],
																					 "levels": [],
																					 "action": "create",
																					 "type": 1003,
																					 "fields": [] }]
	nested_field
end
def full_option_json_data
	FIELD_TYPES.collect do |field_type|
		get_field({:type => field_type})
	end
end

def generate_form_id
	(0..33).map{ rand(36).to_s(36) }.join
end

def time_in_millis
  (Time.now.to_f.round(3) * 1000).to_i
end

def fields_with_limit(type, limit)
	item_fields = []
	limit += 1
   (1..limit).each do |num_field|
   	 item_fields.push(get_field({type: type, label: "CF_#{num_field}"}))
   	end
   item_fields
end

	def create_catalog_item_with_2_custom_fields
		@category ||= create_service_category
		item = create_service_item(@category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
		item.fields = [:custom_text, :custom_big_number].map { |type| get_field({ type: type }) }
		item.save
		item
	end

  def create_service_item_with_2_multiselect_dropdown_field(category_id, options = {})
    item = create_service_item(category_id, options)
    item.fields = [get_field({ type: :custom_multi_select_dropdown, choices: options[:choices] || field_choices(3)}),
get_field({ type: :custom_multi_select_dropdown, choices: options[:choices] || field_choices(3) })]
    if options && options[:liquidate_subject]
      field_display_name1 = item.fields.first.name.split('_')[0..-2].join('_')
      field_display_name2 = item.fields.second.name.split('_')[0..-2].join('_')
      item.subject = "Request for {{item.name}}: {{custom_field.#{field_display_name1}}} : {{custom_field.#{field_display_name2}}}"
    end
    item.save!
    item
	end

	def create_service_request_ticket_with_custom_fields
		category = create_service_category
		ticket = create_ticket({subject: 'Test ticket for collab Service Request', status: Ticket::TicketField::TicketStatus::OPEN, ticket_type: 'Service Request'})
		item = create_service_item_with_all_custom_fields(category.id, { name: 'Dell laptop' })
		item.category_id = category.id
		item.cost_visibility = true
		item.quantity_visibility = true
		item.cost = Faker::Number.number(digits: 4)
		item.save
		nes_field_data = {
			item.fields[2].name => item.fields[2].choices.map(&:value).first,
			item.fields[2].fields.map(&:name).first => item.fields[2].fields[0].choices.map(&:value).first,
			item.fields[2].fields[0].fields.map(&:name).first => item.fields[2].fields[0].fields[0].choices.map(&:value).first
		}
		dynamic_dd_field = item.fields[0]
		multi_select_dd_field = item.multi_select_dropdown_fields.first
		req_data = nes_field_data.merge({ dynamic_dd_field.name => dynamic_dd_field.choices.map(&:value).first, dynamic_dd_field.fields[0].name => "Test value", item.fields[1].name => @account.cmdb_locations.last.id, multi_select_dd_field.name => multi_select_dd_field.choices.map(&:id).take(2), item.fields[5].name => Time.zone.today.strftime('%d-%m-%Y'), item.fields[8].name => 123, item.fields[10].name => 'this is para value', item.fields.last.name => true})
		requested_item = create_catalog_requested_item(ticket.id, item.id, 1)
		requested_item.from_date = "2021-11-30T00:00:00+05:30"
		requested_item.to_date = "2021-11-30T00:00:00+05:30"
		requested_item.location_id = 1
		requested_item.requested_item_value_attributes = req_data
		requested_item.save
		ticket
	end

	def create_catalog_requested_item_with_additional_requested_item_values(service_request_id, item_id)
		requested_item = create_catalog_requested_item(service_request_id, item_id, 1)
		field = requested_item.item.fields.first
		requested_item.requested_item_value_attributes = {field.name => "test paragraph"}
		requested_item.build_requested_item_value
		requested_item.requested_item_value.build_requested_item_additional_value
		requested_item.requested_item_value.requested_item_additional_value.string_ri_51 = 'test value'
		requested_item.save
		requested_item
	end

	def create_catalog_requested_with_cmdb_requests(service_request_id, item_id, asset_id, options = {})
		requested_item = @account.catalog_items.find(item_id).requested_items.new(account_id: @account.id, is_parent: 1, stage: Catalog::RequestedItem::LOANER_REQUESTED_ITEM_STAGE_KEYS_BY_TOKEN[:requested], quantity: 1)
		requested_item.service_request_id = service_request_id
		requested_item.item_id = item_id
		requested_item.item_type = options[:item_type] || Catalog::ItemConstants::ITEM_TYPE[:permanent]
		requested_item.from_date = options[:from_date] || Time.zone.today + 1
		requested_item.to_date = options[:to_date] || Time.zone.today + 2
		requested_item.save!
		requested_item.cmdb_requests_attributes = { item_ids: asset_id }.transform_keys(&:to_s)
		requested_item.save!
		requested_item
	end
end
