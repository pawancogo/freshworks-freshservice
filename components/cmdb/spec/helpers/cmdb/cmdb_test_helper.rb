
module Cmdb::CmdbTestHelper
  include Contract::ContractConstants
  include CloudFilesHelper

  SELECTABLE_CONFIGURATION_FEATURE = %(snmp_discovery_skip_match_ip discovery_daily_audit)

  def build_config_item(params = {}, group = nil)
    requester_id = params[:requester_id] #|| User.find_by_email("rachel@freshdesk.com").id
    unless requester_id
      user = add_new_user(@account)
      requester_id = user.id
    end
    # name = params[:name] || Faker::Lorem.characters(number: 30)
    account_id =  group ? group.account_id : @account.id
    if params[:ci_type_id]
      ci_type = params[:ci_type_id].is_a?(Integer) ? @account.ci_types.find(params[:ci_type_id]) : @account.ci_types.find(params[:ci_type_id].id)
    else
      ci_type = @account.ci_types.find_by(label: 'Others')
    end
    asset_state = Cmdb::CmdbHelper::IN_USE if params[:usage_type]
    asset_state = params[:asset_state] if params[:asset_state]
    RequestStore.store[:discovery_author] = Cmdb::CmdbHelper::AUTHORS_LABEL[params[:author_type]] if params[:author_type].present? && params[:author_type] != 'User'
    test_ci = FactoryBot.build(:cmdb_config_item,
                                      name: params[:name] || Faker::Lorem.characters(number: 30),
                                      impact: params[:impact] || "#{Cmdb::ConfigItem::BUSINESS_IMPACT.sample[2]}",
                                      ci_type_id: ci_type.id,
                                      level_field_attributes: ci_type.is_hardware? ? get_level_attr(@account.ci_types.hardware.id, ci_type.id, params[:product_id], asset_state) : { },
                                      user_id: params[:user_id],
                                      agent_id: params[:agent_id],
                                      end_of_life: params.key?(:end_of_life) ? params[:end_of_life] : Time.zone.today,
                                      account_id: account_id)
    if params[:attachments]
      test_ci.attachments.build(content: params[:attachments][:resource],
                                    description: params[:attachments][:description],
                                    account_id: test_ci.account_id)
    end
    test_ci.level_field_attributes.merge!(params[:level_field_attributes].stringify_keys) if params [:level_field_attributes]
    test_ci.deleted = params[:deleted] if params[:deleted]
    test_ci.usage_type = params[:usage_type] if params[:usage_type]
    test_ci.location_id = params[:location_id] if params[:location_id]
    test_ci.department_id = params[:department_id] if params[:department_id]
    test_ci.group_id = params[:group_id] if params[:group_id]
    test_ci.asset_tag = params[:asset_tag] if params[:asset_tag]
    test_ci.author_type = params[:author_type] || 'User'
    test_ci.author_id = params[:author_id] || (@agent.id if test_ci.author_type.eql?('User'))
    test_ci.last_updated_source = params[:last_updated_source] if params[:last_updated_source]
    test_ci.last_updated_source_id = params[:last_updated_source_id] if params[:last_updated_source_id]
    test_ci.is_discovery_enabled = params[:is_discovery_enabled] if params.key?(:is_discovery_enabled)
    test_ci.workspace_id = params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    test_ci.created_at = params[:created_at] if params.key?(:created_at)
    test_ci.updated_at = params[:updated_at] if params.key?(:updated_at)
    test_ci.roots_ref_id = params[:roots_ref_id] if params.key?(:roots_ref_id)
    test_ci.display_id = params[:display_id] if params.key?(:display_id)
    test_ci.depreciation_id = params[:depreciation_id] if params.key?(:depreciation_id)
    test_ci.id = params[:id] if params.key?(:id)
    test_ci.device42_id = params[:device42_id] if params[:device42_id]
    test_ci.identifier_hash = params[:identifier_hash] if params[:identifier_hash]
    test_ci.meta = params[:meta] if params.key?(:meta)
    test_ci
  end

  def create_config_item(params = {}, group = nil)
    asset = build_config_item(params, group)
    asset.from_cloud_discovery = params[:from_cloud_discovery] if params[:from_cloud_discovery]
    asset.save
    asset
  end

  def requested_item_value(label, item, service_request)
    @account.catalog_item_fields.new(account_id: "#{@account.id}", name: "#{label}_#{item.id}", label: label, item_id: item.id, column_name: "string_ri_01", field_type: "custom_text", col_type: "text", position: 1, visible_in_portal: 1).save!
    req_item = create_catalog_requested_item(service_request.id, item.id, 1)
    req_item_value = req_item.build_requested_item_value
    req_item_value.requested_item_id = req_item.id
    req_item_value.string_ri_01 = "Existing Text"
    req_item_value.save!
    req_item
  end

  def create_cmdb_request(params)
    item = params[:item]
    requestable = params[:requestable]
    create_hash = {
      item_id: item.id,
      requestable_id: requestable.id,
      requestable_type: requestable.class.to_s,
      account_id: @account.id,
      item_type: params[:item_type] || Cmdb::Request::ITEM_TYPE[:cmdb_config_item]
    }
    FactoryBot.create(:cmdb_request, create_hash)
  end

  def create_project_cmdb_request(item_id, project_id)
    FactoryBot.create(:cmdb_request, item_id: item_id,
                            requestable_id: project_id,
                            requestable_type: "Project",
                            account_id: @account.id
                            )
  end

  def create_cmdb_component(params = {})
      component = FactoryBot.build(:cmdb_component)
      manufacturer = Faker::Name.name 
      model = Faker::Name.name 
      cpu_speed = rand(0..100) 
      hash = HashWithIndifferentAccess.new({:manufacturer => manufacturer, :cpu_speed => cpu_speed, :no_of_cores => rand(1..10), :model => model, :socket => rand(1..5000), :cores_per_socket => rand(1..20), :logical_processor => Faker::Name.name, :hyperthread => Faker::Name.name})
      final_hash = HashWithIndifferentAccess.new({"#{manufacturer}-#{model}-#{cpu_speed}" => hash})
      component.data_set = params[:from_discovery] ? params[:data_set] : final_hash
      component.from_discovery = true if params[:from_discovery]
      component.config_item_id = params[:config_item_id] || config_item.id
      component.component_type = params[:component_type] || component_type
      component.save!
      component
  end

  def data_set_attr
    { :manufacturer => Faker::Name.name, 
      :cpu_speed => rand(1..100), 
      :no_of_cores => rand(1..10), 
      :model => Faker::Name.name, 
      :socket => Faker::Name.name, 
      :cores_per_socket => rand(1..20), 
      :logical_processor => Faker::Name.name, 
      :hyperthread => Faker::Name.name }
  end

  def create_cmdb_expense args={}
    expense = FactoryBot.build(:cmdb_expense)
    expense.expense_type = args[:expense_type] || rand(1..4) 
    expense.item_type = Cmdb::Expense::ITEM_TYPES[:cmdb_config_item]
    expense.item_id = config_item.id
    expense.save!
    expense
  end
 
  def create_contract(options= {})
    file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') } if options[:include_attachments]
    cntr_type = options[:contract_type] || Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:lease]
    @contract = FactoryBot.build(:cmdb_contract, current_data_attributes: options[:current_data_attributes].merge({ cntr_type: cntr_type, approver_id: options[:current_data_attributes].key?(:approver_id) ? options[:current_data_attributes][:approver_id] : ((@user.id if @user) || @agent.id) }))
    @contract.contract_type = cntr_type
    attachment_builder(@contract,[{:resource => file[:content]}],{}) if options[:include_attachments]
    # Handle vendor_id/application_id assignment based on device42 integration
    if Account.current.itam_powered_from_device42?
      @contract.d42_vendor_id = options[:d42_vendor_id] if options[:d42_vendor_id]
      @contract.d42_application_id = options[:d42_application_id] if options[:d42_application_id]
    else
      @contract.vendor_id = options[:vendor_id] || "#{@account.itil_vendors.first.id}"
      @contract.application_id = options[:application_id] if options[:application_id]
    end
    @contract.current_data.delegatee_id = @agent.id
    @contract.status = options[:status] if options[:status]
    @contract.license_type = options[:license_type] if options[:license_type]
    # Set default license_type for software contracts to prevent validation errors
    @contract.license_type = Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume] if cntr_type == Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software] && @contract.license_type.nil?
    @contract.current_data.requester_id = (@user.id if @user) || @agent.id
    @contract.group_id = options[:group_id] if options[:group_id]
    @contract.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    @contract.account_id = @account.id
    @contract.save!
    @contract
  end

  def create_contract_type(options = {})
    @contract_type = FactoryBot.build(:cmdb_contract_type)
    @contract_type.approval_required = options[:approval_required] || false
    @contract_type.account_id = @account.id
    @contract_type.save!
    @contract_type
  end

  def create_cmdb_application(options= {})
    @application = FactoryBot.build(:cmdb_applications)
    @application.name = options[:name] if options[:name]
    @application.status_id = options[:status] if options[:status]
    @application.manufacturer_id = options[:manufacturer_id] if options[:manufacturer_id]
    @application.account_id = @account.id
    @application.user_id = options[:managed_by_id] if options[:managed_by_id]
    @application.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    @application.application_type = options[:app_type] if options[:app_type]
    @application.custom_field = options[:custom_field_data] if options[:custom_field_data]
    @application.last_users_discovery_date = options[:last_users_discovery_date] if options[:last_users_discovery_date]
    @application.last_installations_discovery_date = options[:last_installations_discovery_date] if  options[:last_installations_discovery_date]
    @application.is_synced_to_central = options[:is_synced_to_central] if options.key?(:is_synced_to_central)
    @application.save!
    @application
  end

  def get_asset_association_field_headers(fields = Cmdb::AssetAssociationConfigFields.default_config(:requester_portal))
    name_label_map = Cmdb::AssetAssociationConfigFields.default_field_labels
    type_fields_ids = fields.map { |f| f[:type_field_id] }.compact
    name_label_map.merge!(type_field_labels(type_fields_ids)) if type_fields_ids
    fields.map do |field|
      key = field[:name].present? ? :name : :type_field_id
      value = field[:name] || field[:type_field_id]
      {
        "#{key}": value,
        label: Cmdb::AssetAssociationConfigFields.translate_label(*name_label_map[value]),
        position: field[:position]
      }
    end
  end

  def type_field_labels(type_field_ids)
    type_fields = Account.current.ci_type_fields.visible.where(id: type_field_ids)
    type_fields.each_with_object({}) do |field, hsh|
      hsh[field.id] = ["ci_type_fields.#{field.field_type}", field.label]
    end
  end

  def discard_usage_data_bits(usage_data, last_discovery_date)
    date_diff = (Time.zone.now.utc.iso8601.to_date) - last_discovery_date
    bits_to_be_retained = (Software::ApplicationConstants::USAGE_MASK_CONSTANT >> date_diff)
    ((usage_data & bits_to_be_retained) << date_diff)
  end

  def create_cmdb_application_form
    @account.cmdb_application_form.destroy if @account.cmdb_application_form
    app_form_fields = Itil::SoftwareDefaultFields.get_default_fields
    custom_field = {label: 'Authentication', type: Cmdb::ApplicationForm::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], custom: true, default: false, required: false, choices: [{id: 1, value: 'okta', position:1}, {id: 2, value:'azure', position:2}, {id: 3, value:'suite', position:3}]}
    custom_field.merge!({id: SecureRandom.hex(18)})
    app_form_fields << custom_field
    app_form = @account.build_cmdb_application_form(fields: app_form_fields)
    app_form.name = "Test Software Form - #{Time.now.to_i}"
    app_form.module_id = FormService::Constants::FORM_MODULES[:cmdb_application]
    app_form.save!
  end

  def create_cmdb_application_user(options = {})
    application_user = Cmdb::ApplicationUser.new
    application_user.application_id = options[:application_id] if options[:application_id]
    application_user.user_id = options[:user_id] if options[:user_id]
    application_user.contract_id = options[:contract_id] if options[:contract_id]
    application_user.account_id = @account.id
    application_user.save!
    application_user
  end

  def create_cmdb_application_installation(options = {})
    application_installation = Cmdb::ApplicationInstallation.new
    application_installation.application_id = options[:application_id] if options[:application_id]
    application_installation.config_item_id = options[:config_item_id] if options[:config_item_id]
    application_installation.account_id = @account.id
    application_installation.application_version = options[:application_version] if options[:application_version]
    application_installation.bulk_operation = options[:bulk_operation] if options[:bulk_operation]
    application_installation.save!
    application_installation
  end

  def create_cmdb_application_user_additional_data(options = {})
    additional_data = Cmdb::ApplicationUserAdditionalData.new
    additional_data.application_user_id = options[:application_user_id] if options[:application_user_id]
    additional_data.data = options[:data] if options[:data]
    additional_data.account_id = @account.id
    additional_data.save!
    additional_data
  end

  def create_app_source src_name=nil
    @account.cmdb_application_sources.create(value: src_name || Faker::Lorem.characters(number: 15))
  end

  def create_cmdb_application_category(category_name = nil)
    @account.cmdb_application_categories.create(name: category_name || Faker::Lorem.characters(number: 15))
  end

  def create_renewal(accessible_options)
    @contract.build_renewal(accessible_options)
    renewal_attr_setter(@contract.renewal)
    @contract.save!
    @contract
  end

  def create_depreciation args={}
    depreciation = FactoryBot.build(:depreciation, name: args[:name], description: args[:description], years: args[:years], account_id: args[:account_id], depreciation_type: Cmdb::CmdbHelper::DEPRECIATION_TYPE_OPTIONS_BY_TOKEN[:declining_balance])
    depreciation.save
    depreciation
  end

  def create_ci_type args={}
    ci_type = FactoryBot.build(:ci_type, parent_ci_type: args[:parent_ci_type], ancestry: args[:ancestry]&.to_s, ancestry_depth: args[:ancestry_depth] || 0, label: args[:label] || Faker::Lorem.characters(number: 30))
    ci_type.name = ci_type.label.strip().gsub(/\s/, '_').downcase+"_"+(args[:account_id] || @account.id).to_s
    ci_type.save
    ci_type
  end

  def create_ci_type_field args={}
    ci_type_field = FactoryBot.build(:ci_type_field, ci_type_id: args[:ci_type_id] || 4, col_type: args[:col_type] || "text")
    ci_type_field.label = args[:label] if args[:label]
    ci_type_field.field_type = args[:field_type] || "custom_text"
    ci_type_field.name = (ci_type_field[:label] || Faker::Lorem.words(number: 2).join()).strip().gsub(/\s/, '_').downcase + "_" + args[:ci_type_id].to_s
    ci_type_field.name = 'lf_' + ci_type_field.label + '_' + "#{ci_type_field.ci_type_id}" if ci_type_field.field_type == 'custom_lookup'
    ci_type_field.table_name = args[:table_name] || "cmdb_ci_level_0_fields"
    ci_type_field.column_name = args[:column_name] || "string_ci_01"
    ci_type_field.position = args[:position] || 1
    ci_type_field.required = args[:required] || false
    ci_type_field.field_options = args[:field_options] || {}
    ci_type_field.save
    create_multiple_choices({pickable_id: ci_type_field.id, pickable_type: 'Cmdb::CiTypeField', choices: args[:choices]}, args[:count] || 5) if ci_type_field.field_type == 'custom_dropdown'
    ci_type_field
  end

  def create_bo_with_all_field_types(options = {})
    bo_params = {
      'title' => Faker::Name.name,
      'description' => Faker::Name.name,
      'id_field' => true
    }
    business_object = Account.current.business_objects.new(bo_params)
    lego_entity = create_lego_entity(options)
    business_object.lego_entity_id = lego_entity.id
    business_object.save
    business_object.instance_variable_set('@lego_entity', lego_entity)
    [business_object, lego_entity]
  end

  def create_lego_records(business_object)
    record = {}
    business_object.lego_fields.each do |lego_field|
      if lego_field.type.eql?('NUMBER')
        record['bo_display_id'] = 1
      elsif lego_field.type.eql?('TEXT')
        record['text'] = 'dummy'
      end
    end
    [record]
  end

  def create_ci_level0_field_with_product_id(args = {})
    ci_level0_field = FactoryBot.build(:cmdb_ci_level_0_fields, ci_type_id: args[:ci_type_id], bigint_ci_01: args[:bigint_ci_01])
    ci_level0_field.save!
  end

  def create_nested_custom_field args={}
    ci_type_field = FactoryBot.build(:ci_type_field, ci_type_id: args[:ci_type_id] || 4, col_type: "dropdown")
    ci_type_field.name = ci_type_field[:label].strip().gsub(/\s/, '_').downcase+"_"+args[:ci_type_id].to_s
    ci_type_field.field_type = "nested_field"
    ci_type_field.required = args[:required] || false
    ci_type_field.save
    level1_value = create_picklist_value({pickable_id: ci_type_field.id, pickable_type: "Cmdb::CiTypeField"})
    level1_value.save
    nested_level_2_field = FactoryBot.build(:cmdb_nested_field, ci_type_field_id: ci_type_field.id, column_name: "string_ci_02", level: 2)
    nested_level_2_field.name = nested_level_2_field[:label].strip().gsub(/\s/, '_').downcase+"_"+ci_type_field.id.to_s
    nested_level_2_field.save
    level2_value = create_picklist_value({pickable_id: level1_value.id, pickable_type: "Cmdb::PicklistValue"})
    level2_value.save
    nested_level_3_field = FactoryBot.build(:cmdb_nested_field, ci_type_field_id: ci_type_field.id, column_name: "string_ci_03", level: 3)
    nested_level_3_field.name = nested_level_3_field[:label].strip().gsub(/\s/, '_').downcase+"_"+ci_type_field.id.to_s
    nested_level_3_field.save
    level3_value = create_picklist_value({pickable_id: level2_value.id, pickable_type: "Cmdb::PicklistValue"})
    level3_value.save
    ci_type_field
  end

  def nested_field_hash(custom_field)
    nested_values = [custom_field.picklist_values.first]
    nested_values << Cmdb::PicklistValue.where(pickable_id: nested_values[0].id).first
    nested_values << Cmdb::PicklistValue.where(pickable_id: nested_values[1].id).first
    field_names = [custom_field.name]
    nested_hash = {field_names[0] => nested_values[0].value}
    custom_field.nested_fields.each do |nested_field|
      field_names.push(nested_field.name)
      nested_hash[field_names[nested_field.level - 1]] = nested_values[nested_field.level - 1].value
    end
    { field_names: field_names, field_values: nested_hash }
  end

  def create_cmdb_nested_field(args = {})
    ci_type_field = FactoryBot.build(:ci_type_field, ci_type_id: args[:ci_type_id] || @account.ci_types.find_by(label:'Consumable').id, col_type: "dropdown")
    ci_type_field.name = ci_type_field[:label].strip().gsub(/\s/, '_').downcase + "_" + args[:ci_type_id].to_s
    ci_type_field.field_type = "nested_field"
    ci_type_field.required = args[:required] || false
    ci_type_field.save
    cmdb_nested_field = FactoryBot.build(:cmdb_nested_field, ci_type_field_id: ci_type_field.id, column_name: "string_ci_02", level: 2)
    cmdb_nested_field.name = cmdb_nested_field[:label].strip().gsub(/\s/, '_').downcase + "_" + ci_type_field.id.to_s
    cmdb_nested_field.save
    cmdb_nested_field
  end

  def nested_field_values_hash(custom_nested_field)
    nested_values = [custom_nested_field.picklist_values.first]
    nested_values[1] = Cmdb::PicklistValue.where(pickable_id: nested_values[0].id).first
    nested_values[2] = Cmdb::PicklistValue.where(pickable_id: nested_values[1].id).first
    nested_field_values_hash = {custom_nested_field.name => nested_values[0].value}
    custom_nested_field.nested_fields.each do |nested_field|
      nested_field_values_hash[nested_field.name] = nested_values[nested_field.level - 1].value
    end
    nested_field_values_hash
  end

  def create_multiple_choices(args={}, count)
    choices = (1..count).each_with_object([]) do |index, array|
      array << create_picklist_value(pickable_id: args[:pickable_id], pickable_type: args[:pickable_type], position: index, value: args[:choices]&.[](index - 1))
    end
    choices
  end

  def create_picklist_value args={}
    picklist_value = FactoryBot.build(:cmdb_picklist_value, pickable_id: args[:pickable_id], pickable_type: args[:pickable_type] || "Cmdb::CiTypeField", position: args[:position] || 1)
    picklist_value.value = args[:value] if args[:value]
    picklist_value.save!
    picklist_value
  end

  def create_location(options= {})
    location = FactoryBot.build(:cmdb_location, address_attributes: options[:address_attributes])
    location.name = options[:name] if options[:name]
    location.parent_id = options[:parent_id] if options[:parent_id]
    location.ancestry_depth = options[:depth] || 0
    location.contact_name = options[:contact_name] || Faker::Lorem.words(number: 1).join()
    location.email = options[:email] || Faker::Internet.email
    location.phone = options[:phone] || Faker::Lorem.words(number: 1).join()
    location.workspace_id = options[:workspace_id] if options[:workspace_id]
    location.save!
    location
  end

  def create_finance_depreciation
    finance_depreciation = FactoryBot.build(:cmdb_finance_depreciation)
    finance_depreciation.save!
    finance_depreciation
  end

  def create_cmdb_relationship
    relationship = FactoryBot.build(:cmdb_relationship_type)
    relationship.account_id = @account.id
    relationship.save!
    relationship
  end

  def create_cmdb_ci_relationship(relationship_id, primary_id = nil, secondary_id = nil, primary_type = 'Cmdb::ConfigItem', secondary_type = 'Cmdb::ConfigItem')
    config_item_primary = create_config_item if primary_id.nil?
    config_item_secondary = create_config_item if secondary_id.nil?
    cmdb_ci_rel = Cmdb::CiRelationship.new(relationship_id: relationship_id, account_id: @account.id, primary_id: primary_id || config_item_primary.id,
                                           primary_type: primary_type, secondary_id: secondary_id || config_item_secondary.id,
                                           secondary_type: secondary_type, is_manual: 1)
    cmdb_ci_rel.save!
    cmdb_ci_rel
  end

  def create_department
    Itil::Department.create!({ name: Faker::Lorem.characters(number: 15) })
  end

  def install_docusign
    installed_application = FactoryBot.build(
                                                :installed_application,
                                                application_id: Integrations::Application.find_by(name: 'docusign').id,
                                                account_id: @account.id,
                                                configs: {
                                                  inputs: {
                                                    username: "karthickbabu@freshdesk.com",
                                                    password: "D9QcmvW5T1YCgCYmUNf/LkFXKFGEFafRzIfjShyuSXupOJhj1+07twk0Ygas
                                                    gu4xCgSVxdMx+CK7bdXe+KFmEZNNpiz+y9+LqhPs7orFsALtyaoxeXBh66/y
                                                    w1L1hgXPhjG08p9nbFnfrVk9DEmalk2N+ORnkfc8e5tB64jITFlqcsHz8b0G
                                                    alkPwaGtsK83LHcMuGVM8/L2wIcMJvcnACKfVwAI7qP0MGAIJtpJM4F0fh7n
                                                    r4Akq1Ufh1NEimQS6FfpqX+KJk0msuG/6ABDZxEmN3RVMHEnPBlc/jamPERE
                                                    hQx0OBcfHV8zHObFnjHlQAZTBv+RCMsLLxWPYXj7zA==",
                                                    integrator_key: "FSXX-c58118c0-f163-4a50-ab52-d27beb509b1e"
                                                  }
                                                }
                                              )
    installed_application.save(:validate => false)
    installed_application
  end

  def docusign_login_url
    "https://www.docusign.net/restapi/v2/login_information"
  end

  def docusign_edit_url
    "https://www.freshbugs.com/envelopes/FD-1/views/sender"
  end

  def get_docusign_login_response
    {
      "loginAccounts" => [{
        "accountId" => 1,
        "baseUrl" => 'https://www.freshbugs.com'
      }]
    }
  end

  def get_docusign_error_response
    {
      :errorCode => "404_Resource_not_found"
    }
  end

  def get_docusign_envelope_response
    {
      "envelopeId" => "FD-1"
    }
  end

  def get_docusign_edit_response
    {
      "url" => "/demo.docusign/"
    }
  end

  def create_custom_field_for_contract_type(contract_type,options={})
    custom_field = Cmdb::ContractTypeField.new
    custom_field.account_id = @account.id
    custom_field.contract_type_id = contract_type
    field_name = options[:field_name].presence || "#{Faker::Lorem.characters(number: 30)}"
    custom_field.name = options[:name] ? options[:name] : "cf_" + field_name
    custom_field.column_name = options[:column_name] ? options[:column_name] : "cf_str01"
    custom_field.label = options[:label] ? options[:label] : field_name
    custom_field.field_type = options[:field_type] ? options[:field_type] : "custom_text"
    custom_field.position = options[:position] ? options[:position] : 1
    custom_field.save!
    custom_field
  end

  def create_contract_type_custom_field_choices(contract_type_field, choices_array = [])
    choices_array.each do |c|
      contract_type_field.custom_field_choices.create(value: c[:value], position: c[:position])
    end
  end

  def disable_all_other_types(ci_type_id)
    other_ci_types = @account.ci_types.where([ " id not in (?) ", ci_type_id])
    other_ci_types.each {|typ| typ.update_attribute(:disabled, true)}
  end

  def enable_ci_types
    ci_types = @account.ci_types.all
    ci_types.each {|typ| typ.update_attribute(:disabled, false)}
  end

  def create_csv_file(file_location, headers, values)
    File.delete(file_location) if File.exist?(file_location)
    CSV.open(file_location,'w',:write_headers => true, :headers => headers) do |row|
      values.each do |i|
        row << i
      end
    end
  end

  def read_csv_file(file_location)
    csv_file = File.read(csv_file_location)
    CSV.parse(csv_file,:headers=>true)
  end

  def destroy_all_ci_by_name(name)
    cis = @account.config_items.where("name like '%#{name}%'")
    cis.destroy_all if cis.present?
  end

  def set_field_as_mandatory(params = {})
    field_hash = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS[params[:name]].except(:category)
    field_hash["name"] = params[:name]
    field_hash["required"] = true
    field_hash["is_unique"] = params[:is_unique] || false
    field = @account.ci_type_fields.build(field_hash)
    field.save
    field
  end

  def redis_key
    session_id = session[:session_id]
    Itil::RedisKeys::CMDB_ASSET_FILTERS % {account_id: @account.id, user_id: User.first.id, session_id: session_id}
  end

  def get_fake_value_for(field)
    case(field.col_type)
      when "text"
        Faker::Lorem.characters(number: 5) + Time.now.hash.to_s
      when "paragraph"
        Faker::Lorem.paragraph(sentence_count: 10)
      when "bigint"
        rand(Cmdb::CmdbConstants::MAX_BIGINT_VAL)
      when "number"
        rand(1000).to_f
      when "checkbox"
        [true, false].sample
      when "date"
        # Time.zone.now.to_fs(:db)
        DateTime.strptime(Time.zone.now.to_fs(:db), Cmdb::ConfigItem::DATE_FORMAT_FOR_RESQUE[1]).to_fs(:db)
      when "dropdown"
        # When picklist_values are empty, choices is [] and [].sample is nil — avoid nil.last (order/setup flakiness).
        (field.dom_type == "dropdown") ? (field.choices.sample&.last || "") : ""
    end
  end

  # Compares levelfield_values to discovery payload custom_fields. Checkbox values may appear as
  # true/false vs 1/0 vs "true"/"1" depending on JSON/AR serialization (see include_root_in_json).
  def assert_levelfield_matches_discovery_custom_field(cf, asset_type_properties, custom_fields_by_label)
    expected_raw = custom_fields_by_label[cf.label]
    actual_raw = asset_type_properties[cf.name]
    checkbox = cf.col_type.to_s == "checkbox" || cf.field_type.to_s == "custom_checkbox"
    if cf.field_type == "custom_date"
      actual_raw.to_fs(:db).should be_eql expected_raw.to_s
    elsif checkbox
      ActiveModel::Type::Boolean.new.cast(actual_raw).should be_eql ActiveModel::Type::Boolean.new.cast(expected_raw)
    else
      actual_raw.to_s.should be_eql expected_raw.to_s
    end
  end

  def stub_hypertrial_request(response, with_start_token = false, item = config_item)
    url = with_start_token ? %r{#{FreshpipeServiceConfig[:consumers][:activity_serv][:url]}/#{@account.id}/asset/#{item.display_id}\?before=[0-9]+&since=[0-9]+&start_token=[0-9]+} : %r{#{FreshpipeServiceConfig[:consumers][:activity_serv][:url]}/#{@account.id}/asset/#{item.display_id}\?before=[0-9]+&since=[0-9]+$}
    stub_request(:get, url).
         with(
           headers: {
             'Authorization' => "Basic #{FreshpipeServiceConfig[:consumers][:activity_serv][:token]}",
             'Content-Type' => 'application/json'
           }).
         to_return(status: 200, body: response.to_json, headers: {'Content-Type' => 'application/json'})
  end

  def create_config_item_list(count, params)
    assets = []
    count.times do
      assets << create_config_item(params)
    end
    assets
  end

  def create_config_item_list_without_call_back(count, params)
    assets = []
    create_config_item({ ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:services]).id })
    start_id = @account.config_items.last.id
    start_display_id = @account.config_items.last.display_id
    count.times do |index|
      params[:id] = start_id + index + 1
      params[:display_id] = start_display_id + index + 1
      assets << build_config_item(params, nil).attributes
    end
    Cmdb::ConfigItem.import(assets)
    @account.config_items.where("id > #{start_id}")&.to_a
  end

  def cmdb_requests_index_pattern(cmdb_requests: [])
    results = {}
    results[:associated_assets] = cmdb_requests.map do |cmdb_request|
      cmdb_requests_associate_pattern(cmdb_request)
    end
    results
  end

  def cmdb_requests_associate_pattern(cmdb_request)
    {}.tap do |result|
      result[:id] = cmdb_request.id
      result[:config_item] = cmdb_request_config_pattern(cmdb_request.item)
      result["#{cmdb_request.requestable.class.name.demodulize.downcase}_id"] = cmdb_request.requestable.display_id
    end
  end

  def cmdb_request_config_pattern(config_item)
    {}.tap do |result|
      result[:id] = config_item.id
      result[:name] = config_item.name
      result[:display_id] = config_item.display_id
      result[:agent_id] = config_item.agent_id
      result[:user_id] = config_item.user_id
      result[:created_at] = config_item.created_at
      result[:updated_at] = config_item.updated_at
      result[:department_name] = config_item.department_id? ? config_item.department.name : nil
      result[:location_name] = config_item.location_id ? config_item.location.name : nil
      result[:impact] = { id: config_item.impact, name: Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS_BY_KEY[config_item.impact] }
      result[:asset_type] = config_item.ci_type.label
      result[:user_name] = config_item.user_id ? config_item.user.name : nil
      result[:is_hardware] = config_item.hardware?
      result[:host_name] = (config_item.is_active? && config_item.hardware? && config_item.is_computer? && config_item.hostname.present?) ? config_item.hostname : nil
      result[:asset_permission] = @agent.has_asset_permission?(config_item)
      result[:is_cloud_action_supported] = config_item.cloud? && Cmdb::CmdbConstants::TAKE_ACTION_SUPPORTED_CI_TYPES.include?(config_item.ci_type.ref_id) && Cmdb::CmdbHelper::SOURCE_ID_MAPPING_KEYS.include?(config_item.author_type) && Account.current.itam_deprecated_cloud_actions?
      result[:source_asset_ids] = config_item.source_asset_ids
    end
  end

  def enable_ad_user_sync_for_advanced_itam_flag
    @account.enable_itam_powered_from_device42! unless @account.itam_powered_from_device42?
    @account.enable_ad_user_sync_for_advanced_itam!
    @account.clear_account_additional_settings_from_cache
  end

  def disable_ad_user_sync_for_advanced_itam_erm_flag
    @account.clear_ad_user_sync_for_advanced_itam!
    @account.clear_itam_powered_from_device42! if @account.itam_powered_from_device42?
    @account.clear_account_additional_settings_from_cache
  end

  private

  def get_level_attr(hardware_ci, ci_type_id, product_id, asset_state = nil)
    product_id = create_itil_product(ci_type_id: ci_type_id).id if product_id.blank?
    { "asset_state_#{hardware_ci}" => "#{asset_state || rand(1..5)}" , "product_#{hardware_ci}" => "#{product_id}"}
  end
  def renewal_attr_setter(renewal, options = {})
    renewal.status = STATUS_KEYS_BY_TOKEN[:pending]
    renewal.history_type = HISTORY_KEYS_BY_TOKEN[:future]
    renewal.requester = @user
    renewal.delegatee_id = @contract.delegatee_id
  end

  def enable_discovery_configuration_feature(configuration_feature)
    if SELECTABLE_CONFIGURATION_FEATURE.include?(configuration_feature)
      @account.features.reload.send(:"#{configuration_feature}").create
    else
      @account.send(:"enable_#{configuration_feature}!")
    end
  end

  def disable_discovery_configuration_feature(configuration_feature)
    if SELECTABLE_CONFIGURATION_FEATURE.include?(configuration_feature)
      @account.features.reload.send(:"#{configuration_feature}").destroy
    else
      @account.send(:"clear_#{configuration_feature}!")
    end
  end

  def new_cloud_hierarchy_fixtures
    Itil::FeatureConstants::FS_FIXTURES.select { |f| f =~ /^#{([850, 855, 859, 860, 861, 862]).join('_|')}_/ }
  end
end
