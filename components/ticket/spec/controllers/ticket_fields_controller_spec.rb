require_relative '../spec_helper'

RSpec.describe TicketFieldsController do
  include TicketHelper
  include Ticket::TicketFieldsHelper
  include Ticket::TicketFieldsTestHelper
  include WorkspaceHelper
  include ::Ticket::TicketField::Memcache
  include Cmdb::CmdbTestHelper
  include ConfigHelper
  include Itil::BoLegoHelper

  setup :activate_authlogic

  let(:picklist_values) do
    [['Hardware', 'Hardware', [['Computer', 'Computer', []], ['Printer', 'Printer', []], ['Phone', 'Phone', []], ['Peripherals', 'Peripherals', []]]],
     ['Software', 'Software', [['MS Office', 'MS Office', []], ['Adobe Reader', 'Adobe Reader', []], ['Windows', 'Windows', []], ['Chrome', 'Chrome', []]]],
     ['Network', 'Network', [['Access', 'Access', []], ['Connectivity', 'Connectivity', []]]],
     ['Other', 'Other', []]]
  end

  def ticket_field_mapping
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.primary_workspace_display_id)
    Workspace.current.clear_ticket_fields_from_cache
  end

  before do
    Account.fetch_by_id(@account.id).make_current
    User.first.make_current
    @account = Account.current
    @account.ticket_fields_with_nested_fields.custom_fields.each { |custom_field| custom_field.destroy }
    # PREFIX_KEY_FIELDS types store no flexifield_def_entry_id, so `.custom_fields` skips them — clean up each example.
    @account.ticket_fields.where(field_type: Import::CustomField::PREFIX_KEY_FIELDS.keys).destroy_all
    @account.ticket_fields.where(field_type: 'custom_dropdown').destroy_all
    @account.flexifield_def_entries.each(&:destroy)
    @account.reload
    Workspace.current.ticket_fields.reload
    @account.clear_ticket_fields_from_cache
    Workspace.current.clear_ticket_fields_from_cache
    Cache::Memcache::Workspace.clear_field_caches(
      account_id: @account.id,
      entity: 'Helpdesk::TicketField',
      workspace_id: Workspace.current.display_id
    )
    @default_fields = ticket_field_hash(@account.ticket_fields, @account)
    @default_fields.each { |f_d| f_d.delete(:level_three_present) }
    login_admin
  end

  after(:all) do
    @account.clear_ticket_fields_from_cache
  end

  it "should go to the index page" do
    get 'index'
    response.should render_template "itil/ticket_fields/index"
    # response.body.should =~ /New Ticket/
  end

  describe 'Asset association fields' do
    before(:each) do
      ::Config.destroy_ticket_asset_fields!
    end

    let(:fields) { ['name', 'department_name', @account.ci_types.hardware.ci_type_fields.first.id, create_ci_type_field.id] }
    let(:asset_source_fields) { %w(author_type created_user_name last_updated_source last_updated_user_name) }

    it 'should return ci_fields_json from constant when no configs are present' do
      asset_field_labels = get_asset_association_field_headers
      get :index
      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end

    it 'should return asset association fields from configs when configs are present' do
      config = create_asset_association_config('ticket', fields).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])
      get :index
      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end

    it 'should not return workspace field from config when account is single workspace' do
      config_fields_with_workspace = fields + [Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME]
      create_asset_association_config('ticket', config_fields_with_workspace)
      allow(Workspace).to receive(:multi_workspace_mode?).and_return(false)
      get :index
      actual_fields = assigns[:ci_fields_json].map { |field| field[:name] }.compact
      expect(actual_fields).not_to include(Cmdb::AssetAssociationConstants::WORKSPACE_FIELD_NAME)
    end

    it 'should return asset association fields for msp mode' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      config = create_asset_association_config('ticket', fields).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])
      get :index
      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end

    it 'should return correct translation from constant when no configs are present' do
      I18n.locale = :fr
      current_user.update(language: "fr")
      config = create_asset_association_config('ticket', fields).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])
      get :index
      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    ensure
      I18n.locale = I18n.default_locale
      current_user.update(language: I18n.default_locale.to_s)
    end

    it 'should return asset fields from configs when custom_fields are present' do
      config = create_asset_association_config('ticket', fields).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])
      get :index
      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end

    it 'should return ci_fields_json with asset created/last updated source fields' do
      config = create_asset_association_config('ticket', fields.concat(asset_source_fields)).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])
      get :index
      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end

    it 'should return asset association fields with asset created/last updated source fields for msp mode' do
      allow_any_instance_of(Account).to receive(:msp_enabled?).and_return(true)
      config = create_asset_association_config('ticket', fields.concat(asset_source_fields)).config
      asset_field_labels = get_asset_association_field_headers(config[:asset_association_fields])
      get :index
      assigns[:ci_fields_json].each_with_index do |field, i|
        expect(field).to be_eql(asset_field_labels[i])
      end
    end
  end

  it "should go to the ticket fields json" do
    request.env["HTTP_ACCEPT"] = "application/json"
    get 'index', :format => "json"
    data_json = JSON.parse(response.body)
    requester_entry = data_json.find { |e| e.dig('ticket_field', 'label') == 'Requester' }
    expect(requester_entry).to be_present
  end

  it 'should list ticket fields when log_v2_calls_from_mkp enabled' do
    request.env['HTTP_ACCEPT'] = 'application/json'
    allow_any_instance_of(TicketFieldsController).to receive(:log_v2_requests_from_mkp?).and_return(true)
    get :index, format: :json
    expect(response.status).to be(200)
  end

  it "should display department msp label in msp mode in ticket fields json" do
    request.env["HTTP_ACCEPT"] = "application/json"
    @account.features.msp_plugin.create
    get 'index', :format => "html"
    response.body.should =~ /#{I18n.t("ticket_fields.fields.department_msp")}/
    @account.features.msp_plugin.destroy
  end

  it 'should update a status field label' do
    allow_any_instance_of(Account).to receive(:ticket_field_custom_label?).and_return(true)
    begin
      custom_label = 'update_status_label'
      @default_fields.detect { |field| field[:field_type] == 'default_status' }.merge!({ action: 'edit', type: 'dropdown', label: custom_label })
      put :update, params: { jsonData: @default_fields.to_json }
      modified_status = @account.ticket_fields.find_by(name: 'status')
      expect(modified_status[:label]).to eql(custom_label)
    end
  end

  context 'verify workspace order save' do
    it 'should update workspace order' do
      reorderlist = {}
      Account.current.itsm_workspaces.each { |ws| ws.update(position: 0) }
      temp_ws = create_workspaces({ name: Faker::Lorem.characters(number: 10),
                                    state: 1,
                                    template_type: 2
                                  }
      )
      workspaces = Account.current.itsm_workspaces.visible
      workspaces.each_with_index do |ws, index|
        reorderlist[ws.id] = index + 1
      end
      begin
        put :update, params: { jsonData: @default_fields.to_json, reorderlist: reorderlist.to_json }
        workspaces.reload
        expect(workspaces.map(&:position)).to eql([1, 2])
        result = controller.send(:ws_scoper)
        expect(result.map(&:position)).to eql([1, 2])
        temp_ws.destroy!
      end
    end
  end

  context 'verify workspace order save workspace_reorder' do
    it 'should update workspace order' do
      reorderlist = {}
      Account.current.itsm_workspaces.each { |ws| ws.update(position:0) }
      temp_ws = create_workspaces({ name: Faker::Lorem.characters(number: 10),
                                    state: 1,
                                    template_type: 2
                                  }
      )
      workspaces = Account.current.itsm_workspaces.visible
      workspaces.each_with_index do |ws, index|
        reorderlist[ws.id] = index + 1
      end
      begin
        xhr :put, :workspace_reorder, { reorderlist: reorderlist.to_json }
        expect(response).to be_successful
        workspaces.reload
        expect(workspaces.map(&:position)).to eql([1, 2])
        temp_ws.destroy!
      end
    end
  end

  it 'should update a source field label' do
    allow_any_instance_of(Account).to receive(:ticket_field_custom_label?).and_return(true)
    begin
      custom_label = 'update_source_label'
      @default_fields.detect { |field| field[:field_type] == 'default_source' }.merge!({ action: 'edit', type: 'dropdown', label: custom_label })
      put :update, params: { jsonData: @default_fields.to_json }
      modified_source = @account.ticket_fields.find_by(name: 'source')
      expect(modified_source[:label]).to eql(custom_label)
    end
  end

  it "should create a custom field" do
    put :update, params: { :jsonData => @default_fields.push({:type => "paragraph",
                                                    :field_type => "custom_paragraph",
                                                    :label => "Problem",
                                                    :label_in_portal => "Problem",
                                                    :description => "",
                                                    :required => false,
                                                    :required_for_closure => false,
                                                    :visible_in_portal => true,
                                                    :editable_in_portal => true,
                                                    :required_in_portal => false,
                                                    :id => nil,
                                                    :choices => [],
                                                    :levels => [],
                                                    :action => "create"}).to_json }
    @account.ticket_fields.find_by(label: "Problem").should be_an_instance_of(Helpdesk::TicketField)
  end

  it 'should handle empty label_in_portal while creating a custom field' do
    put :update, params: { jsonData: @default_fields.push({type: 'paragraph',
                                                    field_type: 'custom_paragraph',
                                                    label: 'Problem',
                                                    label_in_portal: nil,
                                                    description: '',
                                                    required: false,
                                                    required_for_closure: false,
                                                    visible_in_portal: true,
                                                    editable_in_portal: true,
                                                    required_in_portal: false,
                                                    id: nil,
                                                    choices: [],
                                                    levels: [],
                                                    action: 'create'}).to_json }
    @account.ticket_fields.find_by(label_in_portal: 'Problem').should be_an_instance_of(Helpdesk::TicketField)
  end

  it "should drop and update cache when field configuration is updated" do
    old_cache = @account.ticket_fields_from_cache&.map(&:label)
    @account.clear_ticket_fields_from_cache
    field_label = Faker::Lorem.characters(number: 10)
    begin
      put :update, params: { jsonData: @default_fields.push({type:"text",
                                                      field_type: "custom_text",
                                                      label: field_label,
                                                      label_in_portal: field_label,
                                                      description: "",
                                                      required: false,
                                                      required_for_closure: false,
                                                      visible_in_portal: true,
                                                      editable_in_portal: true,
                                                      required_in_portal: false,
                                                      id: nil,
                                                      choices: [],
                                                      levels: [],
                                                      action: "create"}).to_json }
      @account.ticket_fields.find_by(label: field_label).should be_an_instance_of(Helpdesk::TicketField)
      new_cache = @account.ticket_fields_from_cache&.map(&:label)
      new_field = new_cache - old_cache
      expect(new_field[0]).to eql field_label
    ensure
      @account.ticket_fields.find_by(label: field_label)&.destroy
    end
  end

  it "should create a new custom_content field" do
    label_name = Faker::Lorem.characters(number: 10)
    put :update, params: { jsonData: @default_fields.push({type:"content",
                                                 field_type: "custom_content",
                                                 label: label_name,
                                                 label_in_portal: label_name,
                                                 description: "",
                                                 required: false,
                                                 required_for_closure: false,
                                                 visible_in_portal: true,
                                                 editable_in_portal: true,
                                                 required_in_portal: false,
                                                 id: nil,
                                                 field_options: {content_details: Faker::Lorem.characters(number: 20)},
                                                 choices: [],
                                                 levels: [],
                                                 action: "create"}).to_json }
    @account.ticket_fields.find_by(label: label_name).should be_an_instance_of(Helpdesk::TicketField) if @account.ticket_fields.find_by(label: label_name).present?
  end

 it "should create a custom field with non English characters" do
    put :update, params: { :jsonData => @default_fields.push({:type => "paragraph",
                                                    :field_type => "custom_paragraph",
                                                    :label => "అవును",
                                                    :label_in_portal => "Problem",
                                                    :description => "",
                                                    :visible_in_portal => true,
                                                    :editable_in_portal => true,
                                                    required_in_portal: false,
                                                    visible_in_approvals_page: true,
                                                    :id => nil,
                                                    :choices => [],
                                                    :action => "create"}).to_json }
    field = @account.ticket_fields.find_by(label: "అవును")
    field.should be_an_instance_of(Helpdesk::TicketField)
    field.name.remove("_#{@account.id}").should_not be_blank
    field.field_options.dig('meta', 'visible_in_approvals_page').should be_truthy
  end

  it "should create non English section fields" do
    cf = create_custom_dropdown_field_and_add_section
    sectn = cf.sections.first
    parsed_cf = JSON.parse(cf.to_json)
    json_cf = parsed_cf["ticket_field"]
    field_info = @default_fields.push(json_cf)
    label = "విభాగాము"
    section_data = [ { "id" => sectn.id, "label" => sectn.label, "section_fields" => [ { "position" => 1, "field_type" => "custom_dropdown", "field_name" => label } ], "picklist_ids" => [ { "picklist_value_id" => cf.reload.picklist_values.first.id} ], "action" => "save", "parent_field_id" => cf.id } ]
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    put :update, params: { jsonData: field_info.push( { field_type: "custom_dropdown",
                                                  type: "dropdown",
                                                  label: label,
                                                  label_in_portal: label,
                                                  description: "Non English section field",
                                                  visible_in_portal: true,
                                                  editable_in_portal: true,
                                                  required_in_portal: false,
                                                  action: "create",
                                                  field_options: { section: true },
                                                  id: nil,
                                                  picklist_values_attributes: [ {"value" => "First Choice", "position" => 1, "_destroy" => 0 }, { "value" => "Second Choice", "position" => 2, "_destroy" => 0 } ] } ).to_json,
                   jsonSectionData: section_data.to_json
                  }
    new_section_field = sectn.section_fields.first
    assert_equal(new_section_field.section_id, sectn.id)
    assert_equal(new_section_field.base_field.label, label)
    all_section_fields_cache = @account.section_fields_with_field_values_mapping_cache
    expect(all_section_fields_cache.detect { |sec_field| sec_field.id.eql?(new_section_field.id) }).to be_present
    @account.remove_instance_variable(:@section_fields_with_field_values_mapping_cache)
    active_section_fields = @account.section_fields_with_field_values_mapping_cache(exclude_archived: true)
    expect(active_section_fields.detect { |sec_field| sec_field.id.eql?(new_section_field.id) }).to be_present
  end

  it 'should only update the fields position - success scenario' do
    field1, field2 = @account.ticket_fields.last(2)
    field1_pos, field2_pos = field1.position, field2.position
    fields_positional_info = [{id: field1.id, position: field2.position, field_options: field1.field_options, update_position: true, action: "edit", choices: []},
                              {id: field2.id, position: field1.position, field_options: field2.field_options, update_position: true, action: "edit", choices: []}]
    put :update, params: { jsonData: fields_positional_info.to_json }
    expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
    expect(field1.reload.position).to eq(field2_pos)
    expect(field2.reload.position).to eq(field1_pos)
  end

  it 'should only update the fields position- failure scenario' do
    field1, field2 = @account.ticket_fields.last(2)
    field1_pos, field2_pos = field1.position, field2.position
    fields_positional_info = [{id: field1.id, position: field2.position, field_options: field1.field_options, update_position: true, action: "edit", choices: []},
                              {id: field2.id, position: field1.position, field_options: field2.field_options, update_position: true, action: "edit", choices: []}]
    allow_any_instance_of(Helpdesk::TicketField).to receive(:update).and_return(false)
    put :update, params: { jsonData: fields_positional_info.to_json }
    expect(field1.reload.position).to eq(field1_pos)
    expect(field2.reload.position).to eq(field2_pos)
  end

  it "should create a custom dependant field" do
    # ffs_01 and ffs_02 are created here
    begin
      labels = %w(Nationality Player)
      field_choices = [
        { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
          { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
          { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
        ] },
        { 'label' => 'England', 'position' => '0', 'nested_options' => [
          { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alec Stewart', 'position' => '0', 'nested_options' => []},
          { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
        ] }
      ]
      put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                    type: 'dropdown',
                                                    field_type: 'nested_field',
                                                    label: labels[0],
                                                    label_in_portal: labels[0],
                                                    description: '',
                                                    required: false,
                                                    required_for_closure: false,
                                                    visible_in_portal: true,
                                                    editable_in_portal: true,
                                                    required_in_portal: false,
                                                    visible_in_approvals_page: true,
                                                    id: nil,
                                                    choices: field_choices,
                                                    levels: [{ label:labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                               id: nil, position: 4, type: 'dropdown', action: 'create' }
                                                            ],
                                                    action: 'create'
                                                  })).to_json }
      expect(flash[:error]).to be_blank
      expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
      @account.ticket_fields.reload
      parent_label = @account.ticket_fields.find_by(label: labels[0])
      parent_label.should be_an_instance_of(Helpdesk::TicketField)
      parent_label.nested_ticket_fields.find_by(label: labels[1]).should be_an_instance_of(Helpdesk::NestedTicketField)
      parent_aus = parent_label.picklist_values.find_by(value: 'England')
      parent_aus.should be_an_instance_of(Helpdesk::PicklistValue)
      parent_aus.pickable_type.should eql('Helpdesk::TicketField')
      parent_aus.sub_picklist_values.find_by(value: 'Alec Stewart').should be_an_instance_of(Helpdesk::PicklistValue)
      parent_aus.sub_picklist_values.find_by(value: 'Alec Stewart').pickable_type.should eql('Helpdesk::PicklistValue')
      parent_label.field_options.dig('meta', 'visible_in_approvals_page').should be_truthy
      nested_fields_cache = @account.nested_fields_from_cache
      expect(nested_fields_cache.detect { |field| field.name.eql?(parent_label.name) }).to be_present
      active_nested_fields_cache = @account.nested_fields_from_cache(exclude_archived: true)
      expect(active_nested_fields_cache.detect { |field| field.name.eql?(parent_label.name) }).to be_present
    end
  end

  it "should create a custom dropdown field" do
    begin
      label = "custom_dd_#{SecureRandom.hex(8)}"
      field_choices = [
        { 'label' => 'Freshdesk', 'position' => '0', 'nested_options' => [] },
        { 'label' => 'Freshservice', 'position' => '0', 'nested_options' => [] },
        { 'label' => 'Freshchat', 'position' => '0', 'nested_options' => [] }
      ]
      pv_attr = [{'value' => 'Freshdesk'}, {'value' => 'Freshservice'}, {'value' => 'Freshchat'}]
      put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                    type: 'dropdown',
                                                    field_type: 'custom_dropdown',
                                                    label: label,
                                                    label_in_portal: label,
                                                    description: '',
                                                    required: false,
                                                    required_for_closure: false,
                                                    visible_in_portal: true,
                                                    editable_in_portal: true,
                                                    required_in_portal: false,
                                                    visible_in_approvals_page: true,
                                                    id: nil,
                                                    choices: field_choices,
                                                    picklist_values_attributes: pv_attr,
                                                    levels: nil,
                                                    action: 'create'
                                                  })).to_json }
      expect(flash[:error]).to be_blank
      expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
      @account.ticket_fields.reload
      custom_field = @account.ticket_fields.find_by(label: label)
      custom_field.should be_an_instance_of(Helpdesk::TicketField)
      custom_field.picklist_values.size.should be_eql(3)
      pl_val = custom_field.picklist_values.find_by(value: 'Freshchat')
      pl_val.should be_an_instance_of(Helpdesk::PicklistValue)
      pl_val.pickable_type.should eql('Helpdesk::TicketField')
      custom_field.field_options.dig('meta', 'visible_in_approvals_page').should be_truthy
      @account.clear_ticket_fields_from_cache
      dropdown_cache = @account.custom_dropdown_fields_from_cache
      expect(dropdown_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
      active_dropdown_cache = @account.custom_dropdown_fields_from_cache(exclude_archived: true)
      expect(active_dropdown_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
      event_fields_cache = @account.event_flexifields_with_ticket_fields_from_cache
      expect(event_fields_cache.detect { |field| field.flexifield_name.eql?(custom_field.column_name) }).to be_present
      active_event_fields_cache = @account.event_flexifields_with_ticket_fields_from_cache(exclude_archived: true)
      expect(active_event_fields_cache.detect { |field| field.flexifield_name.eql?(custom_field.column_name) }).to be_present
      def_entries_cache = @account.flexifields_with_ticket_fields_from_cache
      expect(def_entries_cache.detect { |field| field.flexifield_name.eql?(custom_field.column_name) }).to be_present
      active_def_entries_cache = @account.flexifields_with_ticket_fields_from_cache(exclude_archived: true)
      expect(active_def_entries_cache.detect { |field| field.flexifield_name.eql?(custom_field.column_name) }).to be_present
      all_custom_fields_cache = @account.all_ticket_custom_fields
      expect(all_custom_fields_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
      active_all_custom_fields_cache = @account.all_ticket_custom_fields(exclude_archived: true)
      expect(active_all_custom_fields_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
      ticket_fields_cache = @account.active_ticket_fields_from_cache
      expect(ticket_fields_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
      @account.ticket_picklists_cached_by_pickable
      @account.clear_picklists_cache
      @account.clear_ticket_fields_from_cache
      active_ticket_fields_cache = @account.active_ticket_fields_from_cache
      expect(active_ticket_fields_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
    end
  end

  it "should edit a custom field" do
    flexifield_def_entry = FactoryBot.build(
                                              :flexifield_def_entry,
                                              flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                              flexifield_alias: "solution_#{@account.id}",
                                              flexifield_name: "ff_text03",
                                              account_id: @account.id
                                            )
    flexifield_def_entry.save
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
                                      :name => "solution_#{@account.id}",
                                      :flexifield_def_entry_id => flexifield_def_entry.id)
    custom_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    put :update, params: { :jsonData => @default_fields.push({:field_type => "custom_paragraph",
                                                    :id => custom_field.id,
                                                    :name => "solution_#{@account.id}",
                                                    :label => "Solution",
                                                    :label_in_portal => "Solution",
                                                    :description => "",
                                                    :position => 3,
                                                    :required => false,
                                                    :required_for_closure => false,
                                                    :visible_in_portal => false,
                                                    :editable_in_portal => false,
                                                    :required_in_portal => false,
                                                    visible_in_approvals_page: false,
                                                    :choices => [],
                                                    :levels => nil,
                                                    :field_options => nil,
                                                    :type => "paragraph",
                                                    :action => "edit"}).to_json }
    expect(flash[:error]).to be_blank
    expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))

    @account.reload
    custom_field = @account.ticket_fields.find_by(label: "Solution")
    custom_field.should be_an_instance_of(Helpdesk::TicketField)
    custom_field.visible_in_portal.should be_falsey
    custom_field.editable_in_portal.should be_falsey
    custom_field.field_options.dig('meta', 'visible_in_approvals_page').should be_falsey
  end

  it "should edit a custom dropdown field" do
    labels = ['Freshmovies']
    # ffs_04 is created here
    flexifield_def_entry = FactoryBot.build(
                                              :flexifield_def_entry,
                                              flexifield_def_id: @account.flexi_field_defs.find_by(module: "Ticket").id,
                                              flexifield_alias: "#{labels[0].downcase}_#{@account.id}",
                                              flexifield_name: "ffs_04",
                                              flexifield_order: 5,
                                              flexifield_coltype: "dropdown",
                                              account_id: @account.id
                                            )
    flexifield_def_entry.save

    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                            :name => "#{labels[0].downcase}_#{@account.id}",
                                            :label => labels[0],
                                            :label_in_portal => labels[0],
                                            :field_type => "custom_dropdown",
                                            :description => "",
                                            :flexifield_def_entry_id => flexifield_def_entry.id)
    parent_custom_field.save
    @account.reload

    field_choices = [["Get Smart","0"],
                     ["Pursuit of Happiness","0"],
                     ["Armaggedon","0"]
                     ]
    pv_attr = [{"value" => "Get Smart"},
               {"value" => "Pursuit of Happiness"},
               {"value" => "Armaggedon"}
               ]

    picklist_vals_l1 = []
    field_choices.map(&:first).each_with_index do |l1_val, index1|
      picklist_vals_l1 << FactoryBot.build(:picklist_value, account_id: @account.id,
                                            :pickable_type => 'Helpdesk::TicketField',
                                            :pickable_id => parent_custom_field.id,
                                            :position => index1+1,
                                            :value => l1_val)
      picklist_vals_l1.last.save
    end
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
    Workspace.current.ticket_fields.reload
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
    Workspace.current.clear_ticket_fields_from_cache
    edited_plv_id = @account.ticket_fields.find_by(label: labels[0]).picklist_values.find_by(value: "Armaggedon").id
    put :update, params: { :jsonData => @default_fields.push({:field_type => "custom_dropdown",
                                                    :id => parent_custom_field.id,
                                                    :name => "#{labels[0].downcase}_#{@account.id}",
                                                    :label => labels[0],
                                                    :label_in_portal => labels[0],
                                                    :description => "",
                                                    :position => 5,
                                                    :required => false,
                                                    :required_for_closure => false,
                                                    :visible_in_portal => false,
                                                    :editable_in_portal => false,
                                                    :required_in_portal => false,
                                                    choices: [
                                                      { 'label' => 'Get Smart', 'position' => '1', 'nested_options' => [] },
                                                      { 'label' => 'Pursuit of Happiness', 'position' => '2', 'nested_options' => [] },
                                                      { 'label' => 'Cast Away', 'position' => '3', 'nested_options' => [] }
                                                    ],
                                                    :picklist_values_attributes => [{"value" => "Get Smart", :id => picklist_vals_l1[0].id},
                                                                                    {"value" => "Pursuit of Happiness", :id => picklist_vals_l1[1].id},
                                                                                    {"value" => "Cast Away", :id => picklist_vals_l1[2].id }
                                                                                    ],
                                                    :levels => nil,
                                                    :field_options => nil,
                                                    :type => "dropdown",
                                                    :action => "edit"}).to_json }
    parent_custom_field = @account.ticket_fields.find_by(label: labels[0])
    parent_custom_field.should be_an_instance_of(Helpdesk::TicketField)
    parent_custom_field.picklist_values.find_by(value: "Cast Away").should be_an_instance_of(Helpdesk::PicklistValue)
    parent_custom_field.picklist_values.find_by(value: "Cast Away").pickable_type.should eql "Helpdesk::TicketField"
    parent_custom_field.picklist_values.find_by(value: "Cast Away").id.should be_eql(edited_plv_id)

    parent = parent_custom_field.picklist_values.find_by(value: "Cast Away")
    parent.should be_an_instance_of(Helpdesk::PicklistValue)
    parent.pickable_type.should eql "Helpdesk::TicketField"
    parent_custom_field.picklist_values.find_by(value: "Armaggedon").should be_nil
    parent_custom_field.picklist_values.find_by(value: "Cast Away").should be_an_instance_of(Helpdesk::PicklistValue)
  end

  it "should edit a custom dependant field" do
    flexifield_def_entry = []
    labels = ['Nation', 'Memorial']
    # ffs_05 and ffs_06 are created here
    (0..1).each do |nested_field_id|
      flexifield_def_entry[nested_field_id] = FactoryBot.build(
                                                                  :flexifield_def_entry,
                                                                  flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                                  flexifield_alias: "#{labels[nested_field_id].downcase}_#{@account.id}",
                                                                  flexifield_name: "ffs_0#{nested_field_id + 5}",
                                                                  flexifield_order: 5,
                                                                  flexifield_coltype: "dropdown",
                                                                  account_id: @account.id)
      flexifield_def_entry[nested_field_id].save
    end

    field_choices = [
      { 'label' => 'India', 'position' => '0', 'nested_options' => [
        { 'label' => 'Taj Mahal', 'position' => '0', 'nested_options' => []},
        { 'label' => 'Victoria Memorial', 'position' => '0', 'nested_options' => []},
        { 'label' => 'The India Gate', 'position' => '0', 'nested_options' => []}
      ] },
      { 'label' => 'United States of America', 'position' => '0', 'nested_options' => [
        { 'label' => 'Statue of Liberty', 'position' => '0', 'nested_options' => []},
        { 'label' => 'The Liberty Bell', 'position' => '0', 'nested_options' => []},
        { 'label' => 'Washington Monument', 'position' => '0', 'nested_options' => []}
      ] }
    ]
    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                            name: "#{labels[0].downcase}_#{@account.id}",
                                            label: labels[0],
                                            label_in_portal: labels[0],
                                            field_type: "nested_field",
                                            description: "",
                                            flexifield_def_entry_id: flexifield_def_entry[0].id,
                                            choices: field_choices)
    parent_custom_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })

    nested_field = FactoryBot.build(:nested_ticket_field, account_id: @account.id,
                                     :name => "#{labels[1].downcase}_#{@account.id}",
                                     :flexifield_def_entry_id => flexifield_def_entry[1].id,
                                     :label => labels[1],
                                     :label_in_portal => labels[1],
                                     :ticket_field_id => parent_custom_field.id,
                                     :level => 2)
    nested_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    @account.reload
    put :update, params: { :jsonData => @default_fields.push({:field_type => "nested_field",
                                                    :id => parent_custom_field.id,
                                                    :name => "#{labels[0].downcase}_#{@account.id}",
                                                    :label => labels[0],
                                                    :label_in_portal => labels[0],
                                                    :description => "",
                                                    :position => 5,
                                                    :required => false,
                                                    :required_for_closure => false,
                                                    :visible_in_portal => false,
                                                    :editable_in_portal => false,
                                                    :required_in_portal => false,
                                                    :choices => field_choices,
                                                    :levels => [{:label=>"Monument", :label_in_portal=>"Monument", :description=>"", :level=>2,
                                                                 :id => nested_field.id, :position=>5, :type=>"dropdown",
                                                                 :action=>"edit"}
                                                                ],
                                                    :field_options => nil,
                                                    :type => "dropdown",
                                                    :action => "edit"}).to_json }
    parent_custom_field = @account.ticket_fields.find_by(label: labels[0])
    parent_custom_field.should be_an_instance_of(Helpdesk::TicketField)
    parent_custom_field.picklist_values.find_by(value: "United States of America").should be_an_instance_of(Helpdesk::PicklistValue)
    parent_custom_field.picklist_values.find_by(value: "United States of America").pickable_type.should eql "Helpdesk::TicketField"

    parent_usa = parent_custom_field.picklist_values.find_by(value: "United States of America")
    parent_usa.should be_an_instance_of(Helpdesk::PicklistValue)
    parent_usa.pickable_type.should eql "Helpdesk::TicketField"
    parent_usa.sub_picklist_values.find_by(value: "Statue of Liberty").should be_an_instance_of(Helpdesk::PicklistValue)
    parent_usa.sub_picklist_values.find_by(value: "Statue of Liberty").pickable_type.should eql "Helpdesk::PicklistValue"
    parent_custom_field.required_in_portal.should be_falsey
  end

  it "should delete a custom field" do
    flexifield_def_entry = FactoryBot.build(
                                              :flexifield_def_entry,
                                              flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                              flexifield_alias: "incident_#{@account.id}",
                                              flexifield_name: "ff_text04",
                                              account_id: @account.id)
    flexifield_def_entry.save
    custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                     :name => "incident_#{@account.id}",
                                     :label => "Incident",
                                     :label_in_portal => "Incident",
                                     :flexifield_def_entry_id => flexifield_def_entry.id)
    custom_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    @account.reload
    put :update, params: { :jsonData => @default_fields.push({:field_type => "custom_paragraph",
                                                    :id => custom_field.id,
                                                    :name => "incident_#{@account.id}",
                                                    :label => "Incident",
                                                    :label_in_portal => "Incident",
                                                    :description => "Test",
                                                    :position => 1,
                                                    :required => false,
                                                    :required_for_closure => false,
                                                    :visible_in_portal => true,
                                                    :editable_in_portal => true,
                                                    :required_in_portal => false,
                                                    :choices => [],
                                                    :levels => nil,
                                                    :field_options => nil,
                                                    :type => "paragraph",
                                                    :action => "delete"}).to_json }
    @account.ticket_fields.find_by(label: "Incident").should be_nil
  end

  it 'should archive a custom field' do
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
                                      name: "archived_field_#{@account.id}",
                                      flexifield_def_entry_id: nil, prefered_ff_col: 'cpf_80')

    custom_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    @account.reload
    put :update, params: { jsonData: @default_fields.push({ field_type: 'custom_paragraph',
                                                    id: custom_field.id,
                                                    state: Helpdesk::TicketField::FIELD_STATES[:archived],
                                                    action: 'edit' }).to_json }
    custom_field = @account.ticket_fields.find_by(name: 'archived_field_1')
    custom_field.should be_an_instance_of(Helpdesk::TicketField)
    @account.memoized_archived_ticket_fields.key?(custom_field.name).should be_truthy
    @account.memoized_archived_ticket_fields_by_column_name.key?(custom_field.column_name || custom_field.prefered_ff_col).should be_truthy
  ensure
    custom_field.destroy!
  end

  it "should update choices of default_category field" do
    category_field = @account.ticket_fields.category_field
    category_field.picklist_values.destroy_all if category_field
    @default_fields.reject! { |x| x[:field_type].eql?("default_category") }
    choice1 = Faker::Lorem.characters(number: 10)
    choice2 = Faker::Lorem.characters(number: 10)
    field_choices = [
      { 'label' => choice1, 'position' => '0', 'nested_options' => []},
      { 'label' => choice2, 'position' => '0', 'nested_options' => []}
    ]
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    put :update, params: { jsonData: @default_fields.push( { field_type: "default_category",
                                                    id: category_field.id,
                                                    name: category_field.name,
                                                    label: category_field.label,
                                                    label_in_portal: category_field.label_in_portal,
                                                    description: category_field.description,
                                                    position: category_field.position,
                                                    state: category_field.state,
                                                    required: false,
                                                    required_for_closure: false,
                                                    visible_in_portal: true,
                                                    editable_in_portal: true,
                                                    required_in_portal: false,
                                                    choices: field_choices,
                                                    levels: category_field.levels,
                                                    field_options: category_field.field_options,
                                                    type: category_field.field_type,
                                                    action: "edit" } ).to_json }
    category_field.reload
    expect(category_field.choices.flatten).to include(choice1)
    expect(category_field.choices.flatten).to include(choice2)
  end

  it "should delete a custom dependant field" do
    flexifield_def_entry = []
    labels = ['Country', 'State', 'City']
    # ffs_07, ffs_08 and ffs_09 are created here
    (0..2).each do |nested_field_id|
      flexifield_def_entry[nested_field_id] = FactoryBot.build(
                                                                  :flexifield_def_entry,
                                                                  flexifield_def_id: @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id,
                                                                  flexifield_alias: "#{labels[nested_field_id].downcase}_#{@account.id}",
                                                                  flexifield_name: "ffs_0#{nested_field_id + 7}",
                                                                  flexifield_order: 6,
                                                                  flexifield_coltype: "dropdown",
                                                                  account_id: @account.id)
      flexifield_def_entry[nested_field_id].save
      @account.reload
    end

    field_choices = [
      { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
        { 'label' => 'New South Wales',
          'position' => '0',
          'nested_options' => [{ 'label' => 'Sydney', 'position' => '0', 'nested_options' => [] }] },
        { 'label' => 'Queensland',
          'position' => '0',
          'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0', 'nested_options' => [] }] }
      ] },
      { 'label' => 'USA', 'position' => '0', 'nested_options' => [
        { 'label' => 'California',
          'position' => '0',
          'nested_options' =>
          [
            { 'label' => 'Burlingame', 'position' => '0', 'nested_options' => [] },
            { 'label' => 'Los Angeles', 'position' => '0', 'nested_options' => [] }
          ] },
        { 'label' => 'Texas',
          'position' => '0',
          'nested_options' =>
          [
            { 'label' => 'Houston', 'position' => '0', 'nested_options' => [] },
            { 'label' => 'Dallas', 'position' => '0', 'nested_options' => [] }
          ] }
      ] }
    ]

    parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
                                            name: "#{labels[0].downcase}_#{@account.id}",
                                            label: labels[0],
                                            label_in_portal: labels[0],
                                            field_type: "nested_field",
                                            description: "",
                                            flexifield_def_entry_id: flexifield_def_entry[0].id,
                                            choices: field_choices)
    parent_custom_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    nested_field_vals = []
    (1..2).each do |nf|
      nested_field_vals[nf - 1] = FactoryBot.build(:nested_ticket_field, account_id: @account.id,
                                                  :name => "#{labels[nf].downcase}_#{@account.id}",
                                                  :flexifield_def_entry_id => flexifield_def_entry[nf].id,
                                                  :label => labels[nf],
                                                  :label_in_portal => labels[nf],
                                                  :ticket_field_id => parent_custom_field.id,
                                                  :level => nf+1)
      nested_field_vals[nf-1].save
    end

    field_choices_del = [
      { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
        { 'label' => 'New South Wales', 'position' => '0', 'nested_options' => [] },
        { 'label' => 'Queensland', 'position' => '0', 'nested_options' => [] }
      ] },
      { 'label' => 'USA', 'position' => '0', 'nested_options' => [
        { 'label' => 'California', 'position' => '0', 'nested_options' => [] },
        { 'label' => 'Texas', 'position' => '0', 'nested_options' => [] }
      ] }
    ]
    put :update, params: { :jsonData => @default_fields.push({:field_type => "nested_field",
                                                    :id => parent_custom_field.id,
                                                    :name => "#{labels[0].downcase}_#{@account.id}",
                                                    :label => labels[0],
                                                    :label_in_portal => labels[0],
                                                    :description => "",
                                                    :position => 6,
                                                    :required => false,
                                                    :required_for_closure => false,
                                                    :visible_in_portal => true,
                                                    :editable_in_portal => true,
                                                    :required_in_portal => false,
                                                    :choices => field_choices_del,
                                                    :levels => [{:label => "State", :label_in_portal => "State", :description => "",
                                                                 :level => 2, :id => nested_field_vals[0].id, :position => 6, :type => "dropdown", :action => "edit"},
                                                                {:label => "", :label_in_portal =>"", :description=>"",
                                                                 :level => 3, :id => nested_field_vals[1].id, :position => 6, :type => "dropdown", :action => "delete"}
                                                                ],
                                                    :field_options => nil,
                                                    :type => "dropdown",
                                                    :action => "edit"}).to_json }
    parent_custom_field = @account.ticket_fields.find_by(label: labels[0])
    parent_custom_field.should be_an_instance_of(Helpdesk::TicketField)
    parent_custom_field.nested_ticket_fields.last[:label].blank?
  end

  it "should go to the ticket fields xml" do
    request.env["HTTP_ACCEPT"] = "application/xml"
    get 'index', :format => "xml"
    data_xml = Hash.from_trusted_xml(response.body)
    ticket_field = data_xml['helpdesk_ticket_fields'].detect { |field| field['label_in_portal'] == 'Requester' }
    expect(ticket_field['label_in_portal']).to eq('Requester')
  end

  it "should delete a custom status" do
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}.merge!({:action => "edit", :type => "dropdown"})
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}[:choices].push({
                                                                                             :status_id => 0,
                                                                                             :name => "test delete",
                                                                                             :customer_display_name => "test delete",
                                                                                             :stop_sla_timer => false,
    :deleted => false})
    put :update, params: { :jsonData => @default_fields.to_json }
    @default_fields = ticket_field_hash(@account.ticket_fields, @account)
    @default_fields.map{|f_d| f_d.delete(:level_three_present)}
    new_status_id = @default_fields.detect{ |field| field[:field_type] == 'default_status'}[:choices].last[:status_id]
    tkt = create_ticket({:status => new_status_id})
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}.merge!({:action => "edit", :type => "dropdown"})
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}[:choices].last.merge!(:deleted => true)
    put :update, params: { :jsonData => @default_fields.to_json }
    @default_fields = ticket_field_hash(@account.ticket_fields, @account)
    @default_fields.map{|f_d| f_d.delete(:level_three_present)}
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}[:choices].last[:deleted].should be false
  end

  it "should edit a custom status" do
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}.merge!({:action => "edit", :type => "dropdown"})
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}[:choices].push({
                                                                                             :status_id => 0,
                                                                                             :name => "test edit",
                                                                                             :customer_display_name => "test edit",
                                                                                             :stop_sla_timer => true,
    :deleted => false})
    put :update, params: { :jsonData => @default_fields.to_json }
    @account.instance_variable_set(:@ticket_status_values_from_cache, nil)
    @default_fields = ticket_field_hash(@account.ticket_fields, @account)
    @default_fields.map{|f_d| f_d.delete(:level_three_present)}
    new_status_id = @default_fields.detect{ |field| field[:field_type] == 'default_status'}[:choices].last[:status_id]
    tkt = create_ticket({:status => new_status_id})
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}.merge!({:action => "edit", :type => "dropdown"})
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}[:choices].last.merge!(:stop_sla_timer => false)
    put :update, params: { :jsonData => @default_fields.to_json }
    @account.instance_variable_set(:@ticket_status_values_from_cache, nil)
    @default_fields = ticket_field_hash(@account.ticket_fields, @account)
    @default_fields.map{|f_d| f_d.delete(:level_three_present)}
    @default_fields.detect{ |field| field[:field_type] == 'default_status'}[:choices].last[:stop_sla_timer].should be false
  end

  it 'should edit a default status' do
    allow_any_instance_of(Account).to receive(:ticket_field_custom_label?).and_return(true)
    begin
      custom_label = 'edit_status_choice'
      @default_fields.detect { |field| field[:field_type] == 'default_status' }.merge!({ action: 'edit', type: 'dropdown' })
      @default_fields.detect { |field| field[:field_type] == 'default_status' }[:choices].first.merge!({ name: custom_label })
      put :update, params: { jsonData: @default_fields.to_json }
      modified_status = @account.ticket_statuses.first
      expect(modified_status.name).to eql custom_label
    end
  end

  it "should make attach ci visible_in_portal and allow ci search" do
    put :update, params: { :cmdbJsonData => ({:attach_ci_visible => true,
                                    :portal_ci_search => true}).to_json,
                 :jsonData => "{}" }
    key = Redis::RedisKeys.key(:portal_ci_search, @account.id)
    $redis_others.get(key).should eql "true"
    $redis_others.exists(Itil::RedisKeys::DO_NOT_SHOW_ATTACH_CI % {:account_id => @account.id}).should eql false
  end

  it "should make attach ci visible_in_portal and disable ci search" do
    put :update, params: { :cmdbJsonData => ({:attach_ci_visible => true,
                                    :portal_ci_search => false}).to_json,
                 :jsonData => "{}" }
    $redis_others.exists(Redis::RedisKeys.key(:portal_ci_search, @account.id)).should eql false
    $redis_others.exists(Itil::RedisKeys::DO_NOT_SHOW_ATTACH_CI % {:account_id => @account.id}).should eql false
  end

  it "should update asset association config to ticket config" do
    ::Config.destroy_ticket_asset_fields!
    type_field = @account.ci_type_fields.first
    payload = [
      {
        name: "name",
        position: 1
      },
      {
        name: "group_name",
        position: 2
      },
      {
        type_field_id: type_field.id,
        position: 3
      }
    ]
    put :update, params: { jsonData: "{}", assetAssociationConfig: payload.to_json }
    ticket_config = Config.ticket_asset_fields
    assert_equal({ name: payload[0][:name], position: payload[0][:position] }, ticket_config.config[:asset_association_fields][0])
    assert_equal({ name: payload[1][:name], position: payload[1][:position] }, ticket_config.config[:asset_association_fields][1])
    assert_equal({ type_field_id: type_field.id, position: payload[2][:position] }, ticket_config.config[:asset_association_fields][2])
  end

  it "should restrict updating without name for asset association config" do
    ::Config.destroy_ticket_asset_fields!
    Config.ticket_asset_fields = { asset_association_fields: [ {name: "Name", position: 1}]}
    put :update, params: { cmdbJsonData: "{}",
        jsonData: "{}",
        assetAssociationConfig: [
          {
            name: "group_name",
            position: 1
          },
        ].to_json }
    ticket_config = Config.ticket_asset_fields
    assert_equal({ name: "Name", position: 1 } , ticket_config.config[:asset_association_fields][0])
  end

  it "should make attach ci invisible_in_portal and disable ci search" do
    put :update, params: { :cmdbJsonData => ({:attach_ci_visible => false,
                                    :portal_ci_search => false}).to_json,
                 :jsonData => "{}" }
    $redis_others.exists(Redis::RedisKeys.key(:portal_ci_search, @account.id)).should eql false
    $redis_others.get(Itil::RedisKeys::DO_NOT_SHOW_ATTACH_CI % {:account_id => @account.id}).should eql "true"
  end

  context 'process_public_attachment_option' do
    it "should enable attachments visible in public approval page" do
      Account.current.clear_ticket_approval_attachment!
      put :update, params: { public_attachment_json_data: "true", jsonData: "{}" }
      expect(Account.current.ticket_approval_attachment?).to be(true)
    end

    it "should disable attachments visible in public approval page" do
      Account.current.enable_ticket_approval_attachment!
      put :update, params: { public_attachment_json_data: "false", jsonData: "{}" }
      expect(Account.current.ticket_approval_attachment?).to be(false)
      Account.current.enable_ticket_approval_attachment!
    end
  end

  it 'should edit a default source' do
    allow_any_instance_of(Account).to receive(:ticket_field_custom_label?).and_return(true)
    begin
      custom_label = 'edit_source_choice'
      default_source = @account.translated_ticket_sources.first
      @default_fields.detect { |field| field[:field_type] == 'default_source' }.merge!({ action: 'edit', type: 'dropdown'})
      @default_fields.detect { |field| field[:field_type] == 'default_source' }[:choices].each do |src_choice|
        if src_choice[:name] == default_source[:name]
          src_choice[:name] = custom_label
        end
      end
      put :update, params: { jsonData: @default_fields.to_json }
      @account.clear_ticket_sources_from_cache
      modified_source = @account.translated_ticket_sources.first
      modified_source[:name].should_not eql(default_source[:name])
      modified_source[:choice_id].should be_eql(default_source[:choice_id])
    end
  end

  context "custom source choices" do

    before do
      @account.reload
      # added below delete because we need to cover ticket source from fixtures.
      @account.ticket_sources.delete_all
      populate_default_sources(@account)
    end

    it "should add a custom source" do
      @account.clear_ticket_sources_from_cache
      @default_fields.detect{ |field| field[:field_type] == 'default_source'}.merge!({:action => "edit", :type => "dropdown"})
      @default_fields.detect{ |field| field[:field_type] == 'default_source'}[:choices].push({ choice_id: 0,
                                                                                               name: "custom source add",
                                                                                               visible: true,
                                                                                               default: false})
      put :update, params: { :jsonData => @default_fields.to_json }
      new_source = @account.translated_ticket_sources.last
      new_source[:choice_id].should_not be_nil
      new_source[:name].should be_eql("custom source add")
      new_source[:default].should be_falsey
      new_source[:visible].should be_truthy
    end

    it "should edit a custom source" do
      @account.clear_ticket_sources_from_cache
      custom_added_source = @account.translated_ticket_sources.detect { |obj| obj[:name] == "MS Teams" }
      @default_fields = ticket_field_hash(@account.ticket_fields, @account)
      @default_fields.detect{ |field| field[:field_type] == 'default_source'}.merge!({:action => "edit", :type => "dropdown"})
      @default_fields.detect{ |field| field[:field_type] == 'default_source'}[:choices].each do |src_choice|
        if src_choice[:name] == custom_added_source[:name]
          src_choice[:visible] = !custom_added_source[:visible]
        end
      end
      put :update, params: { :jsonData => @default_fields.to_json }
      @account.clear_ticket_sources_from_cache
      modified_source = @account.translated_ticket_sources.detect { |obj| obj[:name] == "MS Teams" }
      modified_source[:visible].should be_eql(!custom_added_source[:visible])
      modified_source[:choice_id].should be_eql(custom_added_source[:choice_id])
    end
  end

  it "picklist_values - update" do
    level1choice, level2choice = Faker::Lorem.word, Faker::Lorem.word
    choices = [
                {
                  'label' => level1choice, 'value' => level1choice, 'choice_enabled' => true, 'nested_options' => [{
                    'label' => level2choice, 'value' => level2choice, 'choice_enabled' => true, 'nested_options' => [
                      {'label' => 'TestNewMac', 'value' => 'TestNewMac', 'choice_enabled' => true, 'nested_options' => []},
                      {'label' => 'TestNewWindows', 'value' => 'TestNewWindows', 'choice_enabled' => true, 'nested_options' => []}
                    ]}
                  ]
                }
              ]
    put :update_category_values, params: { choices: choices.to_json }, format: :js
    expect(@account.category_picklist_values.map(&:value)).to include("Hardware")
  end

  it "category picklist reorder - level 1" do
    level1choice, level2choice = Faker::Lorem.word, Faker::Lorem.word
    choices = [
                {
                  'label' => level1choice, 'value' => level1choice, 'choice_enabled' => true, 'nested_options' => [{
                    'label' => level2choice, 'value' => level2choice, 'choice_enabled' => true, 'nested_options' => [
                      {'label' => 'TestNewMac', 'value' => 'TestNewMac', 'choice_enabled' => true, 'nested_options' => []},
                      {'label' => 'TestNewWindows', 'value' => 'TestNewWindows', 'choice_enabled' => true, 'nested_options' => []}
                    ]}
                  ]
                }
              ]
    put :update_category_values, params: { choices: ActiveSupport::JSON.encode(choices) }, format: :js
    hardware_picklist = @account.category_picklist_values.reload.find_by(value: 'Hardware')
    expect(hardware_picklist).to be_present
  end

  it "category picklist reorder - level 2" do
    level1choice, level2choice = Faker::Lorem.word, Faker::Lorem.word
    choices = [
                {
                  'label' => level1choice, 'value' => level1choice, 'choice_enabled' => true, 'nested_options' => [{
                    'label' => level2choice, 'value' => level2choice, 'choice_enabled' => true, 'nested_options' => [
                      {'label' => 'TestNewMac', 'value' => 'TestNewMac', 'choice_enabled' => true, 'nested_options' => []},
                      {'label' => 'TestNewWindows', 'value' => 'TestNewWindows', 'choice_enabled' => true, 'nested_options' => []}
                    ]}
                  ]
                }
              ]
    put :update_category_values, params: { choices: ActiveSupport::JSON.encode(choices) }, format: :js
    hardware_picklist = @account.category_picklist_values.find_by(value: "Hardware")
    picklist = hardware_picklist.sub_picklist_values.first
    expect(picklist.value).to eq("Computer")
  end

  it "category picklist reorder - level 3" do
    level1choice, level2choice = Faker::Lorem.word, Faker::Lorem.word
    choices = [
                {
                  'label' => level1choice, 'value' => level1choice, 'choice_enabled' => true, 'nested_options' => [{
                    'label' => level2choice, 'value' => level2choice, 'choice_enabled' => true, 'nested_options' => [
                      {'label' => 'TestNewMac', 'value' => 'TestNewMac', 'choice_enabled' => true, 'nested_options' => []},
                      {'label' => 'TestNewWindows', 'value' => 'TestNewWindows', 'choice_enabled' => true, 'nested_options' => []}
                    ]}
                  ]
                }
              ]
    put :update_category_values, params: { choices: ActiveSupport::JSON.encode(choices), level_change: 'true', form_type: :ticket }, format: :js
    hardware_picklist = @account.category_picklist_values.find_by(value: "Hardware")
    peripheral_picklist = hardware_picklist.sub_picklist_values.find_by(value: "Peripherals")
    picklist = peripheral_picklist.sub_picklist_values.first
    expect(picklist.value).to eq("Router")
  end

  it "nested field creation for default category" do
    params = @default_fields
    params.each do |param|
      if param[:field_type].eql?("default_category")
        param[:action] = "edit"
        param[:levels].each do |level|
          nested_field_name = level[:label].eql?("Sub-Category") ? "sub_category" : "item_category"
          level.merge!(action: "create", name: nested_field_name)
        end
      end
    end
    category_field = @account.ticket_fields.category_field
    category_field.nested_ticket_fields.destroy_all
    put :update, params: { :jsonData => params.to_json }
    nested_ticket_fields = category_field.nested_ticket_fields.reload
    expect(nested_ticket_fields.size).to eq(2)
    expect(nested_ticket_fields.find_by(label: "Item").name).to eql("item_category")
    expect(nested_ticket_fields.find_by(label: "Sub-Category").name).to eql("sub_category")
  end

  it "should throw error while creating a custom dependant field with duplicate dropdown field name" do
    begin
      labels = %w(Nationality Player)
      field_choices = [
        { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
          { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
          { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
        ] },
        { 'label' => 'England', 'position' => '0', 'nested_options' => [
          { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alec Stewart', 'position' => '0', 'nested_options' => []},
          { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
        ] }
      ]
      labels1 = ["Player"]
      field_choices1 = [
        { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
        { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
        { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
      ]
      pv_attr = [{"value" => "Jacques Kallis"},
                 {"value" => "AB De Villiers"},
                 {"value" => "Alan Donald"}
                 ]
      put :update, params: { jsonData: @default_fields.push(fetch_default_value_for_field(
                                                    {field_type: "nested_field",
                                                    label: labels[0],
                                                    label_in_portal: labels[0],
                                                    choices: field_choices,
                                                    picklist_values_attributes: nil,
                                                    levels: [{label: labels[1], label_in_portal: labels[1], description: "", level: 2,
                                                                 id: nil, position: 4, type: "dropdown", action: "create"}
                                                                ]}),
                                                  fetch_default_value_for_field(
                                                    {label: labels1[0],
                                                    label_in_portal: labels1[0],
                                                    choices: field_choices1,
                                                    picklist_values_attributes: pv_attr})).to_json }
      parent_label = @account.ticket_fields.find_by(label: labels[0])
      parent_label.should be_an_instance_of(Helpdesk::TicketField)
      parent_label.nested_ticket_fields.find_by(label: labels[1]).should be_an_instance_of(Helpdesk::NestedTicketField)
      parent_aus = parent_label.picklist_values.find_by(value: "England")
      parent_aus.should be_an_instance_of(Helpdesk::PicklistValue)
      parent_aus.pickable_type.should eql "Helpdesk::TicketField"
      parent_aus.sub_picklist_values.find_by(value: "Alec Stewart").should be_an_instance_of(Helpdesk::PicklistValue)
      parent_aus.sub_picklist_values.find_by(value: "Alec Stewart").pickable_type.should eql "Helpdesk::PicklistValue"
      expect(flash["error"]).to include(labels1[0] + ' : ' + I18n.t('common_activities.custom_field_error'))
    ensure
      parent_label.destroy
    end
  end

  it "should throw error while creating a dropdown field with duplicate dependant field name" do
    begin
      labels = %w(Nationality Player)
      field_choices = [
        { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
          { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
          { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
        ] },
        { 'label' => 'England', 'position' => '0', 'nested_options' => [
          { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alec Stewart', 'position' => '0', 'nested_options' => []},
          { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
        ] }
      ]
      labels1 = ["Player"]
      field_choices1 = [
        { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
        { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
        { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
      ]
      pv_attr = [{"value" => "Jacques Kallis"},
                 {"value" => "AB De Villiers"},
                 {"value" => "Alan Donald"}
                 ]
      put :update, params: { jsonData: @default_fields.push(fetch_default_value_for_field(
                                                    {label: labels1[0],
                                                    label_in_portal: labels1[0],
                                                    choices: field_choices1,
                                                    picklist_values_attributes: pv_attr}),
                                                  fetch_default_value_for_field(
                                                    {field_type: "nested_field",
                                                    label: labels[0],
                                                    label_in_portal: labels[0],
                                                    choices: field_choices,
                                                    picklist_values_attributes: nil,
                                                    levels: [{label: labels[1], label_in_portal: labels[1], description: "", level: 2,
                                                                 id: nil, position: 4, type: "dropdown", action: "create"}
                                                                ]})).to_json }
      parent_label = @account.ticket_fields.find_by(label: labels1[0])
      parent_label.should be_an_instance_of(Helpdesk::TicketField)
      parent_label.picklist_values.size.should be_eql(3)
      pl_val = parent_label.picklist_values.find_by(value: "AB De Villiers")
      pl_val.should be_an_instance_of(Helpdesk::PicklistValue)
      pl_val.pickable_type.should eql "Helpdesk::TicketField"
      expect(flash["error"]).to include(labels1[0] + ' : ' + I18n.t('common_activities.custom_field_error'))
    ensure
      parent_label.destroy
    end
  end

  context 'Dependent field choices limit' do
    context 'ESM Account Cases' do
      before_all do
        Account.fetch_by_id(@account.id).make_current
        @account = Account.current
        @dep_cust_field = create_dependent_custom_field(%w(test_custom_country test_custom_state test_custom_city))
        @account.ticket_fields.all_custom_fields.destroy_all
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @primary_ws.make_current
      end

      before(:each) do
        allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
        allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
      end

      after(:each) do
        clear_cache
      end

      it 'should send field_count left for each fields in json response' do
        stub_private_api
        get :index, format: :json
        assert_response(200)
      end

      it 'category field new choices update - update endpoint - ESM' do
        stub_const('Import::CustomField::NESTED_FIELD_CHOICES_LIMIT', 3)
        @global_ws.make_current
        labels = %w(Category Sub-Category Item)
        level1choice, level2choice = Faker::Lorem.word, Faker::Lorem.word
        field_choices = [
                            {
                              'label' => level1choice, 'value' => level1choice, 'choice_enabled' => true, 'nested_options' => [{
                                'label' => level2choice, 'value' => level2choice, 'choice_enabled' => true, 'nested_options' => [
                                  {'label' => 'TestNewMac', 'value' => 'TestNewMac', 'choice_enabled' => true, 'nested_options' => []},
                                  {'label' => 'TestNewWindows', 'value' => 'TestNewWindows', 'choice_enabled' => true, 'nested_options' => []}
                                ]}
                              ]
                            }
                        ]

        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                                                      type: 'dropdown',
                                                                                      field_type: 'default_category',
                                                                                      label: labels[0],
                                                                                      label_in_portal: labels[0],
                                                                                      description: '',
                                                                                      required: false,
                                                                                      required_for_closure: false,
                                                                                      visible_in_portal: true,
                                                                                      editable_in_portal: true,
                                                                                      required_in_portal: false,
                                                                                      visible_in_approvals_page: true,
                                                                                      id: nil,
                                                                                      choices: field_choices,
                                                                                      levels: [
                                                                                                { label:labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                                                                  id: nil, position: 4, type: 'dropdown', action: 'edit' },
                                                                                                { label:labels[2], label_in_portal: labels[2], description: '', level: 3,
                                                                                                  id: nil, position: 4, type: 'dropdown', action: 'edit' },
                                                                                              ],
                                                                                      action: 'edit'
                                                                                  })).to_json }
        expect(@account.category_picklist_values.reload.map(&:value)).not_to include(level1choice)
      end

      it 'nested field new choices update - update endpoint - ESM' do

        @global_ws.make_current
        options = {}
        options[:field_choices] = [
          { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
            { 'label' => 'New South Wales',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
            { 'label' => 'Queensland',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
          ]}
        ]
        dependent_field_labels = [Faker::Lorem.word, Faker::Lorem.word, Faker::Lorem.word]
        allow_any_instance_of(Helpdesk::NestedTicketField).to receive(:workspace).and_return(@global_ws)
        dependent_tkt_field = create_dependent_custom_field(dependent_field_labels, options, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

        level1choice, level2choice = Faker::Lorem.word, Faker::Lorem.word
        field_choices = [
                            {
                              'label' => level1choice, 'value' => level1choice, 'choice_enabled' => true, 'nested_options' => [{
                                'label' => level2choice, 'value' => level2choice, 'choice_enabled' => true, 'nested_options' => [
                                  {'label' => 'TestNewMac', 'value' => 'TestNewMac', 'choice_enabled' => true, 'nested_options' => []},
                                  {'label' => 'TestNewWindows', 'value' => 'TestNewWindows', 'choice_enabled' => true, 'nested_options' => []}
                                ]}
                              ]
                            }
                        ]
        stub_const('Import::CustomField::NESTED_FIELD_CHOICES_LIMIT', 3)
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                                                      type: 'dropdown',
                                                                                      field_type: 'nested_field',
                                                                                      label: dependent_tkt_field.label,
                                                                                      label_in_portal: dependent_tkt_field.label,
                                                                                      description: '',
                                                                                      required: false,
                                                                                      required_for_closure: false,
                                                                                      visible_in_portal: true,
                                                                                      editable_in_portal: true,
                                                                                      required_in_portal: false,
                                                                                      visible_in_approvals_page: true,
                                                                                      id: nil,
                                                                                      choices: field_choices,
                                                                                      levels: [
                                                                                                { label:dependent_field_labels[1], label_in_portal: dependent_field_labels[1], description: '', level: 2,
                                                                                                  id: nil, position: 4, type: 'dropdown', action: 'edit' },
                                                                                                { label:dependent_field_labels[2], label_in_portal: dependent_field_labels[2], description: '', level: 3,
                                                                                                  id: nil, position: 4, type: 'dropdown', action: 'edit' },
                                                                                              ],
                                                                                      action: 'edit'
                                                                                  })).to_json }
        ticket_field = Account.current.ticket_fields_only.find_by(label: dependent_field_labels[0])
        expect(ticket_field.picklist_values.map(&:value)).not_to include(level1choice)
      end

      it 'update_category_values - exceeding choices limit' do

        @global_ws.make_current
        stub_const('Import::CustomField::NESTED_FIELD_CHOICES_LIMIT', 3)
        level1choice, level2choice = Faker::Lorem.word, Faker::Lorem.word
        choices = [
                    {
                      'label' => level1choice, 'value' => level1choice, 'choice_enabled' => true, 'nested_options' => [{
                        'label' => level2choice, 'value' => level2choice, 'choice_enabled' => true, 'nested_options' => [
                            {'label' => 'TestNewMac', 'value' => 'TestNewMac', 'choice_enabled' => true, 'nested_options' => []},
                            {'label' => 'TestNewWindows', 'value' => 'TestNewWindows', 'choice_enabled' => true, 'nested_options' => []}
                        ]}
                      ]
                    }
                  ]
        put :update_category_values, params: { choices: ActiveSupport::JSON.encode(choices), form_type: 'ticket' }, format: :js
        expect(@account.category_picklist_values.reload.map(&:value)).not_to include(level1choice)
      end
    end
  end

  it 'handle level change' do
    handler = described_class.new
    category_field = Account.current.ticket_fields_only.category_field
    allow_any_instance_of(described_class).to receive(:current_account).and_return(Account.current)
    handler.send(:handle_level_change, category_field)
    allow_any_instance_of(Helpdesk::TicketField).to receive(:level_three_present).and_return(false)
    handler.send(:handle_level_change, category_field)
  end

  it "should update custom field with renamed label " do
    allow_any_instance_of(Account).to receive(:ticket_field_custom_label?).and_return(true)
    begin
      new_label = 'Newly updated Impact'
      ticket_field = @account.ticket_fields.find_by(name: "impact")
      @default_fields.detect { |field| field[:field_type] == 'default_impact' }.merge!( { action: 'edit', type: 'dropdown' } )
      @default_fields.map do |field|
        if field[:name] == 'impact'
          field[:label] = new_label
        end
      end
      put :update, params: { jsonData: @default_fields.to_json }
      ticket_field.reload
      (ticket_field.label).should be_eql(new_label)
    end
  end

  it "should update custom field with renamed requester label " do
    allow_any_instance_of(Account).to receive(:ticket_field_custom_label?).and_return(true)
    begin
      new_requester_label = 'Newly updated Priority'
      ticket_field = @account.ticket_fields.find_by(name: 'priority')
      @default_fields.detect { |field| field[:field_type] == 'default_priority' }.merge!( { action: 'edit', type: 'dropdown' } )
      @default_fields.map do |field|
        if field[:name] == 'priority'
          field[:label] = new_requester_label
        end
      end
      put :update, params: { jsonData: @default_fields.to_json }
      ticket_field.reload
      (ticket_field.label).should be_eql(new_requester_label)
    end
  end

  it "should update custom field options with agent choices of urgency" do

    allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
    new_options = [{value: "Urgency - Low", id: 1, customer_display_name: "Low", position: 1, _destroy: 0}, {value: "Medium", id: 2, customer_display_name: "Medium", position: 1, _destroy: 0}, {value: "High", id: 3, customer_display_name: "High", position: 1, _destroy: 0}]
    changed_option = [["Urgency - Low", 1], ["Medium", 2], ["High", 3]]
    ticket_field = @account.ticket_fields.find_by(name: 'urgency')
    @default_fields.detect { |field| field[:field_type] == 'default_urgency' }.merge!( { action: 'edit', type: 'dropdown' } )
    @default_fields.map do |field|
      if field[:name] == 'urgency'
        field[:choices] = new_options
      end
    end
    put :update, params: { jsonData: @default_fields.to_json }
    ticket_field.reload
    Account.current.clear_global_workspace_cache
    Account.current.clear_ticket_fields_from_cache
    (TicketConstants.ticket_customizable_choices('agent_choices', 'urgency')).should be_eql(changed_option)
  end

  it "should update custom field options with agent choices of impact" do

    allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
    new_options = [{value: "Low", id: 1, customer_display_name: "Low", position: 1, _destroy: 0}, {value: "Impact - Medium", id: 2, customer_display_name: "Medium", position: 1, _destroy: 0}, {value: "High", id: 3, customer_display_name: "High", position: 1, _destroy: 0}]
    changed_option = ([["Low", 1], ["Impact - Medium", 2], ["High", 3]])
    ticket_field = @account.ticket_fields.find_by(name: 'impact')
    @default_fields.detect { |field| field[:field_type] == 'default_impact' }.merge!( { action: 'edit', type: 'dropdown' } )
    @default_fields.map do |field|
      if field[:name] == 'impact'
        field[:choices] = new_options
      end
    end
    put :update, params: { jsonData: @default_fields.to_json }
    ticket_field.reload
    Account.current.clear_global_workspace_cache
    Account.current.clear_ticket_fields_from_cache
    (TicketConstants.ticket_customizable_choices('agent_choices', 'impact')).should be_eql(changed_option)
  end

  it "should update custom field options with agent choices of priority" do

    allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
    new_options = [{value: "Low", id: 1, customer_display_name: "Low", position: 1, _destroy: 0}, {value: "Medium", id: 2, customer_display_name: "Medium", position: 1, _destroy: 0}, {value: "Priority - High", id: 3, customer_display_name: "High", position: 1, _destroy: 0}]
    changed_option = ([["Low", 1], ["Medium", 2], ["Priority - High", 3], ["Urgent", 4]])
    ticket_field = @account.ticket_fields.find_by(name: 'priority')
    @default_fields.detect { |field| field[:field_type] == 'default_priority' }.merge!( { action: 'edit', type: 'dropdown' } )
    @default_fields.map do |field|
      if field[:name] == 'priority'
        field[:choices] = new_options
      end
    end
    put :update, params: { jsonData: @default_fields.to_json }
    ticket_field.reload
    Account.current.clear_global_workspace_cache
    Account.current.clear_ticket_fields_from_cache
    (TicketConstants.priority_names).should be_eql(changed_option)
  end

  it "should update custom field options with requester choices of urgency" do

    allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
    new_options = [{value: "Low", id: 1, customer_display_name: "Urgency - Low", position: 1, _destroy: 0}, {value: "Medium", id: 2, customer_display_name: "Medium", position: 1, _destroy: 0}, {value: "High", id: 3, customer_display_name: "High", position: 1, _destroy: 0}]
    changed_option = ([["Urgency - Low", 1], ["Medium", 2], ["High", 3]])
    ticket_field = @account.ticket_fields.find_by(name: 'urgency')
    @default_fields.detect { |field| field[:field_type] == 'default_urgency' }.merge!( { action: 'edit', type: 'dropdown' } )
    @default_fields.map do |field|
      if field[:name] == 'urgency'
        field[:choices] = new_options
      end
    end
    put :update, params: { jsonData: @default_fields.to_json }
    ticket_field.reload
    Account.current.clear_global_workspace_cache
    Account.current.clear_ticket_fields_from_cache
    (TicketConstants.ticket_customizable_choices('requester_choices', 'urgency')).should be_eql(changed_option)
  end

  it "should update custom field options with requester choices of impact" do

    allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
    new_options = [{value: "Low", id: 1, customer_display_name: "Low", position: 1, _destroy: 0}, {value: "Medium", id: 2, customer_display_name: "Impact - Medium", position: 1, _destroy: 0}, {value: "High", id: 3, customer_display_name: "High", position: 1, _destroy: 0}]
    changed_option = ([["Low", 1], ["Impact - Medium", 2], ["High", 3]])
    ticket_field = @account.ticket_fields.find_by(name: 'impact')
    @default_fields.detect { |field| field[:field_type] == 'default_impact' }.merge!( { action: 'edit', type: 'dropdown' } )
    @default_fields.map do |field|
      if field[:name] == 'impact'
        field[:choices] = new_options
      end
    end
    put :update, params: { jsonData: @default_fields.to_json }
    ticket_field.reload
    Account.current.clear_global_workspace_cache
    Account.current.clear_ticket_fields_from_cache
    (TicketConstants.ticket_customizable_choices('requester_choices', 'impact')).should be_eql(changed_option)
  end

  it "should update custom field options with requester choices of priority" do

    allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
    new_options = [{value: "Low", id: 1, customer_display_name: "Low", position: 1, _destroy: 0}, {value: "Medium", id: 2, customer_display_name: "Medium", position: 1, _destroy: 0}, {value: "High", id: 3, customer_display_name: "Priority - High", position: 1, _destroy: 0}]
    changed_option = ([["Low", 1], ["Medium", 2], ["Priority - High", 3], ["Urgent", 4]])
    ticket_field = @account.ticket_fields.find_by(name: 'priority')
    @default_fields.detect { |field| field[:field_type] == 'default_priority' }.merge!( { action: 'edit', type: 'dropdown' } )
    @default_fields.map do |field|
      if field[:name] == 'priority'
        field[:choices] = new_options
      end
    end
    put :update, params: { jsonData: @default_fields.to_json }
    ticket_field.reload
    Account.current.clear_global_workspace_cache
    Account.current.clear_ticket_fields_from_cache
    (TicketConstants.ticket_customizable_choices('requester_choices', 'priority')).should be_eql(changed_option)
  end

  it "should render field options of agent and requester" do

    allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
    new_options = [{value: "Priority - Low - Agent", id: 1, customer_display_name: "Low", position: 1, _destroy: 0}, {value: "Medium", id: 2, customer_display_name: "Medium", position: 1, _destroy: 0}, {value: "High", id: 3, customer_display_name: "Priority - High - Requester", position: 1, _destroy: 0}]
    changed_agent_option = [["Priority - Low - Agent", 1], ["Medium", 2], ["High", 3], ["Urgent", 4]]
    changed_requester_option = [["Low", 1], ["Medium", 2], ["Priority - High - Requester", 3], ["Urgent", 4]]
    ticket_field = @account.ticket_fields.find_by(name: 'priority')
    @default_fields.detect { |field| field[:field_type] == 'default_priority' }.merge!( { action: 'edit', type: 'dropdown' } )
    @default_fields.map do |field|
      if field[:name] == 'priority'
        field[:choices] = new_options
      end
    end
    put :update, params: { jsonData: @default_fields.to_json }
    ticket_field.reload
    Account.current.clear_global_workspace_cache
    Account.current.clear_ticket_fields_from_cache
    agent_options = ticket_field.translated_choices(nil, false, false)
    requester_options = ticket_field.translated_choices(nil, false, true)
    agent_options.should be_eql(changed_agent_option)
    requester_options.should be_eql(changed_requester_option)
  end

  it "should create a new custom lookup field" do
    label_name = Faker::Lorem.characters(number: 10)
    put :update, params: { jsonData: @default_fields.push({type:"lookup",
                                                 field_type: "custom_lookup",
                                                 label: label_name,
                                                 label_in_portal: label_name,
                                                 description: "",
                                                 required: false,
                                                 required_for_closure: false,
                                                 visible_in_portal: true,
                                                 editable_in_portal: true,
                                                 required_in_portal: false,
                                                 id: nil,
                                                 field_options: { data_source: LookupFields::Constants::DATA_SOURCES_KEYS.first, conditions: [] },
                                                 choices: [],
                                                 levels: [],
                                                 action: "create"}).to_json }
    field = @account.ticket_fields.reload.detect { |f| f.label == label_name }
    field.field_type.should be_eql("custom_lookup")
  end

  it "should create a new custom multi lookup field" do
    label_name = Faker::Lorem.characters(number: 10)
    put :update, params: { jsonData: @default_fields.push({type:"multi_lookup",
                                                 field_type: "custom_multi_lookup",
                                                 label: label_name,
                                                 label_in_portal: label_name,
                                                 description: "",
                                                 required: false,
                                                 required_for_closure: false,
                                                 visible_in_portal: true,
                                                 editable_in_portal: true,
                                                 required_in_portal: false,
                                                 id: nil,
                                                 field_options: {data_source: 1, conditions: []},
                                                 choices: [],
                                                 levels: [],
                                                 action: "create"}).to_json }
    field = @account.ticket_fields.reload.detect { |f| f.label == label_name }
    field.field_type.should be_eql("custom_multi_lookup")
  end

  it "should create a new custom lookup field with business object" do
    test_bo, _test_lego_entity = create_test_bo
    begin
      @account.enable_ticket_custom_lookup!
      label_name = Faker::Lorem.characters(number: 10)
      put :update, params: { jsonData: @default_fields.push({type:"lookup",
                                                   field_type: "custom_lookup",
                                                   label: label_name,
                                                   label_in_portal: label_name,
                                                   description: "",
                                                   required: false,
                                                   required_for_closure: false,
                                                   visible_in_portal: true,
                                                   editable_in_portal: true,
                                                   required_in_portal: false,
                                                   id: nil,
                                                   field_options: {data_source: "bo_#{test_bo.id}", conditions: []},
                                                   choices: [],
                                                   levels: [],
                                                   action: "create"}).to_json }
      field = @account.ticket_fields.reload.detect { |f| f.label == label_name }
      field.field_type.should be_eql("custom_lookup")
    ensure
      @account.clear_ticket_custom_lookup!
      test_bo.destroy
    end
  end

  it "should not create a custom lookup field with invalid business object" do
    begin
      @account.enable_ticket_custom_lookup!
      label_name = Faker::Lorem.characters(number: 10)
      put :update, params: { jsonData: @default_fields.push({type:"lookup",
                                                   field_type: "custom_lookup",
                                                   label: label_name,
                                                   label_in_portal: label_name,
                                                   description: "",
                                                   required: false,
                                                   required_for_closure: false,
                                                   visible_in_portal: true,
                                                   editable_in_portal: true,
                                                   required_in_portal: false,
                                                   id: nil,
                                                   field_options: {data_source: 'bo_', conditions: []},
                                                   choices: [],
                                                   levels: [],
                                                   action: "create"}).to_json }
      field = @account.ticket_fields.reload.detect { |f| f.label == label_name }
      expect(field.label).to eq(label_name)
    ensure
      @account.clear_ticket_custom_lookup!
    end
  end

  it 'should create a new custom_multi_select_dropdown field' do
    begin
      label_name = Faker::Lorem.characters(number: 10)
      put :update, params: { jsonData: @default_fields.push({
                                                    type: 'multi_select_dropdown',
                                                    field_type: 'custom_multi_select_dropdown',
                                                    label: label_name,
                                                    label_in_portal: label_name,
                                                    description: '',
                                                    required: false,
                                                    required_for_closure: false,
                                                    visible_in_portal: true,
                                                    editable_in_portal: true,
                                                    required_in_portal: false,
                                                    id: nil,
                                                    field_options: {},
                                                    choices: [],
                                                    levels: [],
                                                    action: 'create'
                                                  }).to_json }
      field = @account.ticket_fields.reload.detect { |f| f.label == label_name }
      field.field_type.should be_eql('custom_multi_select_dropdown')
      multiselect_fields_cache = @account.ticket_multi_select_fields_from_cache
      expect(multiselect_fields_cache[field.name]).to be_present
      active_multiselect_fields_cache = @account.ticket_multi_select_fields_from_cache(exclude_archived: true)
      expect(active_multiselect_fields_cache[field.name]).to be_present
    ensure
    end
  end

  it 'should not create a new dropdown field, if the choice length exceeds 120 characters' do
    label = "new_tf_#{Faker::Name.name}"
    long_choice = SecureRandom.hex(75)
    field_choices = [%w(Freshdesk 0), %w(Freshservice 0), [long_choice, '0']]
    pv_attr = [{'value' => 'Freshdesk'}, {'value' => 'Freshservice'}, {'value' => long_choice}]
    put :update, params: { jsonData: @default_fields.push({ type: 'dropdown',
                                                  field_type: 'custom_dropdown',
                                                  label: label,
                                                  label_in_portal: label,
                                                  description: '',
                                                  required: false,
                                                  required_for_closure: false,
                                                  visible_in_portal: true,
                                                  editable_in_portal: true,
                                                  required_in_portal: false,
                                                  visible_in_approvals_page: true,
                                                  id: nil,
                                                  choices: field_choices,
                                                  picklist_values_attributes: pv_attr,
                                                  levels: nil,
                                                  action: 'create'}).to_json }
    expect(flash[:error].strip).to match("#{label} : #{I18n.t('ticket_fields.fields.dropdown_choice_length')}")
    parent_field = @account.ticket_fields.find_by(label: label)
    expect(parent_field).to eq(nil)
  end

  it 'should not edit an existing dropdown field, if the existing choice length which was lesser than 120 characters, exceeds the limit' do
    begin
      tkt_field = create_custom_field_dropdown("new_tf_#{Faker::Name.name}", %w(choice1 choice2 choice3 choice4))
      ticket_field_mapping
      picklist_choices = tkt_field.reload.picklist_values
      pv_attr = picklist_choices.collect { |fld| {'value' => fld.value, 'id' => fld.id } }
      pv_choices = picklist_choices.collect { |fld| [fld.value, fld.id.to_s] }
      edit_choice_id = pv_attr.last['id']
      long_choice = SecureRandom.hex(75)
      pv_attr.reject! { |x| x['id'] == edit_choice_id }
      pv_choices.reject! { |x| x.last == edit_choice_id.to_s }
      pv_attr.push({ 'value' => long_choice, 'id' => edit_choice_id })
      pv_choices.push([long_choice, edit_choice_id.to_s])
      put :update, params: { jsonData: @default_fields.push({ type: 'dropdown',
                                                    field_type: 'custom_dropdown',
                                                    name: tkt_field.name,
                                                    label: tkt_field.label,
                                                    label_in_portal: tkt_field.label,
                                                    description: '',
                                                    required: false,
                                                    required_for_closure: false,
                                                    visible_in_portal: true,
                                                    editable_in_portal: true,
                                                    required_in_portal: false,
                                                    visible_in_approvals_page: true,
                                                    id: tkt_field.id,
                                                    choices: pv_choices,
                                                    picklist_values_attributes: pv_attr,
                                                    levels: nil,
                                                    action: 'edit'}).to_json }
      expect(flash[:error].strip).to match("#{tkt_field.label} : #{I18n.t('ticket_fields.fields.dropdown_choice_length')}")
    ensure
      tkt_field.destroy
    end
  end

  it 'should allow editing a dropdown field, if an existing choice is greater than 120 characters' do
    begin
      label = "new_tf_#{Faker::Name.name}"
      tkt_field = create_custom_field_dropdown(label, ['choice1', 'choice2', 'choice3', SecureRandom.hex(75)], false)
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID })
      Workspace.current.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace.current.display_id)
      Workspace.current.clear_ticket_fields_from_cache
      picklist_choices = tkt_field.reload.picklist_values
      pv_attr = picklist_choices.collect { |fld| {'value' => fld.value, 'id' => fld.id } }
      pv_choices = picklist_choices.collect { |fld| [fld.value, fld.id.to_s] }
      edit_choice_id = pv_attr.last['id']
      long_choice = SecureRandom.hex(90)
      pv_attr.reject! { |x| x['id'] == edit_choice_id }
      pv_choices.reject! { |x| x.last == edit_choice_id.to_s }
      pv_attr.push({ 'value' => long_choice, 'id' => edit_choice_id })
      pv_choices.push([long_choice, edit_choice_id.to_s])
      put :update, params: { jsonData: @default_fields.push({ type: 'dropdown',
                                                    field_type: 'custom_dropdown',
                                                    name: tkt_field.name,
                                                    label: tkt_field.label,
                                                    label_in_portal: tkt_field.label,
                                                    description: '',
                                                    required: false,
                                                    required_for_closure: false,
                                                    visible_in_portal: true,
                                                    editable_in_portal: true,
                                                    required_in_portal: false,
                                                    visible_in_approvals_page: true,
                                                    id: tkt_field.id,
                                                    choices: pv_choices,
                                                    picklist_values_attributes: pv_attr,
                                                    levels: nil,
                                                    action: 'edit'}).to_json }
      expect(tkt_field.reload.choices.last.first). to eq(long_choice)
    ensure
      tkt_field.destroy
    end
  end

  it 'should not create a new nested field, if the choice length exceeds 120 characters' do
    @account.ticket_fields.all_custom_fields.destroy_all
    labels = %w(Nationality Player)
    long_choice = SecureRandom.hex(75)
    field_choices = [
      { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
        { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
        { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
        { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
      ] },
      { 'label' => 'England', 'position' => '0', 'nested_options' => [
        { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
        { 'label' => 'Alec Stewart', 'position' => '0', 'nested_options' => []},
        { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
      ] }
    ]
    pv_attr = [{'value' => 'Jacques Kallis'}, {'value' => 'AB De Villiers'}, {'value' => long_choice}]
    put :update, params: { jsonData: @default_fields.push(fetch_default_value_for_field({
                                                                                field_type: 'nested_field',
                                                                                label: labels[0],
                                                                                label_in_portal: labels[0],
                                                                                choices: field_choices,
                                                                                picklist_values_attributes: pv_attr,
                                                                                levels: [{ label: labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                                                          id: nil, position: 4, type: 'dropdown', action: 'create' }]
                                                                              })
                                                ).to_json }
    expect(flash[:error].strip).to match("#{labels[0]} : #{I18n.t('ticket_fields.fields.dropdown_choice_length')}")
    parent_field = @account.ticket_fields.find_by(label: labels[0])
    expect(parent_field).to eq(nil)
  end

  context 'Non Filterable Ticket Fields' do
    context 'New Standard Field Limits Scenarios' do
      before do
        @account.reload
        @account.ticket_fields.reload.all_custom_fields.destroy_all
        @account.clear_ticket_fields_from_cache
      end

      it 'Should allow creating new text fields' do
        label = "new_tf_#{Faker::Name.name.parameterize('_')}"
        put :update, params: { jsonData: @default_fields.push({ type: 'text',
                                                      field_type: 'custom_text',
                                                      label: label,
                                                      label_in_portal: label,
                                                      description: '',
                                                      required: false,
                                                      required_for_closure: false,
                                                      visible_in_portal: true,
                                                      editable_in_portal: true,
                                                      required_in_portal: false,
                                                      visible_in_approvals_page: true,
                                                      id: nil,
                                                      action: 'create'
                                                  }).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        text_field = @account.ticket_fields.find_by(label: label)
        expect(text_field.label).to eq(label)
        expect(text_field.field_type).to eq('custom_text')
        expect(text_field.flexifield_def_entry).to eq(nil)
        expect(text_field.prefered_ff_col).to be_present
      end

      it 'Should allow creating new paragraph fields' do
        label = "new_tf_#{Faker::Name.name.parameterize('_')}"
        put :update, params: { jsonData: @default_fields.push({ type: 'paragraph',
                                                      field_type: 'custom_paragraph',
                                                      label: label,
                                                      label_in_portal: label,
                                                      description: '',
                                                      required: false,
                                                      required_for_closure: false,
                                                      visible_in_portal: true,
                                                      editable_in_portal: true,
                                                      required_in_portal: false,
                                                      visible_in_approvals_page: true,
                                                      id: nil,
                                                      action: 'create'
                                                  }).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        text_field = @account.ticket_fields.find_by(label: label)
        expect(text_field.label).to eq(label)
        expect(text_field.field_type).to eq('custom_paragraph')
        expect(text_field.flexifield_def_entry).to eq(nil)
        expect(text_field.prefered_ff_col).to be_present
      end

      it 'Should allow creating upto the maximum limit of text fields' do
        fields_arr = []
        Import::CustomField::NON_FLEXI_LIMITS[:custom_text][:standard].times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          fields_arr << {
                          type: 'text',
                          field_type: 'custom_text',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        expect(@account.memoized_non_filterable_ticket_fields_by_name.count).to eq(Import::CustomField::NON_FLEXI_LIMITS[:custom_text][:standard])
      end

      it 'Should allow creating upto the maximum limit of paragraph fields' do
        fields_arr = []
        Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:standard].times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          fields_arr << {
                          type: 'paragraph',
                          field_type: 'custom_paragraph',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        expect(@account.memoized_non_filterable_ticket_fields_by_name.count).to eq(Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:standard])
      end

      it 'Should allow creating upto the maximum limit of dropdown fields' do
        fields_arr = []
        Import::CustomField::NEW_FLEXIFIELD_LIMITS[:dropdown].times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          choice = SecureRandom.hex(10)
          field_choices = [%w(Freshdesk 0), %w(Freshservice 0), [choice, '0']]
          pv_attr = [{'value' => 'Freshdesk'}, {'value' => 'Freshservice'}, {'value' => choice}]
          fields_arr << {
                          type: 'dropdown',
                          field_type: 'custom_dropdown',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          choices: field_choices,
                          picklist_values_attributes: pv_attr,
                          levels: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        expect(Account.current.ticket_fields.reload.custom_dropdown_fields.count).to eq(Import::CustomField::NEW_FLEXIFIELD_LIMITS[:dropdown])
      end

      it 'Should allow creating upto the maximum limit of date fields' do
        fields_arr = []
        Import::CustomField::NEW_FLEXIFIELD_LIMITS[:date].times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          fields_arr << {
                          type: 'date',
                          field_type: 'custom_date',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        expect(Account.current.ticket_fields.reload.custom_date_fields.count).to eq(Import::CustomField::NEW_FLEXIFIELD_LIMITS[:date])
      end

      it 'Should not allow creating text fields, if the maximum limit is exceeded' do
        fields_arr = []
        (Import::CustomField::NON_FLEXI_LIMITS[:custom_text][:standard] + 5).times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          fields_arr << {
                          type: 'text',
                          field_type: 'custom_text',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:error].strip).to include('Fields Limit reached')
        expect(@account.memoized_non_filterable_ticket_fields_by_name.count).to eq(Import::CustomField::NON_FLEXI_LIMITS[:custom_text][:standard])
      end

      it 'Should not allow creating paragraph fields, if the maximum limit is exceeded' do
        fields_arr = []
        (Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:standard] + 5).times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          fields_arr << {
                          type: 'paragraph',
                          field_type: 'custom_paragraph',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:error].strip).to include('Fields Limit reached')
        expect(@account.memoized_non_filterable_ticket_fields_by_name.count).to eq(Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:standard])
      end

      it 'Should not allow creating dropdown fields, if the maximum limit is exceeded' do
        fields_arr = []
        (Import::CustomField::NEW_FLEXIFIELD_LIMITS[:dropdown] + 5).times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          choice = SecureRandom.hex(10)
          field_choices = [%w(Freshdesk 0), %w(Freshservice 0), [choice, '0']]
          pv_attr = [{'value' => 'Freshdesk'}, {'value' => 'Freshservice'}, {'value' => choice}]
          fields_arr << {
                          type: 'dropdown',
                          field_type: 'custom_dropdown',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          choices: field_choices,
                          picklist_values_attributes: pv_attr,
                          levels: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:error].strip).to include('Fields Limit reached')
        expect(Account.current.ticket_fields.reload.custom_dropdown_fields.count).to eq(Import::CustomField::NEW_FLEXIFIELD_LIMITS[:dropdown])
      end

      it 'Should not allow creating date fields, if the maximum limit is exceeded' do
        fields_arr = []
        (Import::CustomField::NEW_FLEXIFIELD_LIMITS[:date] + 5).times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          fields_arr << {
                          type: 'date',
                          field_type: 'custom_date',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:error].strip).to include('Fields Limit reached')
        expect(Account.current.ticket_fields.reload.custom_date_fields.count).to eq(Import::CustomField::NEW_FLEXIFIELD_LIMITS[:date])
      end
    end

    context 'New Special Field Limits Scenarios' do
      before do
        @account.reload
        @account.ticket_fields.reload.all_custom_fields.destroy_all
        @account.clear_ticket_fields_from_cache
        @account.enable_non_flexi_tf_special_limit!
      end

      after do
        @account.clear_non_flexi_tf_special_limit!
        @account.ticket_fields.reload.all_custom_fields.destroy_all
      end

      it 'Should allow creating upto the maximum limit of paragraph fields' do
        fields_arr = []
        Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:special].times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          fields_arr << {
                          type: 'paragraph',
                          field_type: 'custom_paragraph',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        expect(@account.memoized_non_filterable_ticket_fields_by_name.count).to eq(Import::CustomField::NON_FLEXI_LIMITS[:custom_paragraph][:special])
      end
    end

    context 'Text/Para field column allocation' do
      before do
        @account.reload
        @account.ticket_fields.reload.all_custom_fields.destroy_all
        @account.clear_ticket_fields_from_cache
      end

      it 'Should allow creating new text fields and dropdown fields - different column allocation' do
        dd_label = "new_tf_#{Faker::Name.name}"
        choice = SecureRandom.hex(10)
        field_choices = [%w(Freshdesk 0), %w(Freshservice 0), [choice, '0']]
        pv_attr = [{'value' => 'Freshdesk'}, {'value' => 'Freshservice'}, {'value' => choice}]
        dropdown_field_hash = { type: 'dropdown',
                                field_type: 'custom_dropdown',
                                label: dd_label,
                                label_in_portal: dd_label,
                                description: '',
                                required: false,
                                required_for_closure: false,
                                visible_in_portal: true,
                                editable_in_portal: true,
                                required_in_portal: false,
                                visible_in_approvals_page: true,
                                id: nil,
                                choices: field_choices,
                                picklist_values_attributes: pv_attr,
                                levels: nil,
                                action: 'create'
                              }
        @default_fields.push(dropdown_field_hash)

        txt_label = "new_tf_#{Faker::Name.name.parameterize('_')}"
        txt_field_hash = {
                           type: 'text',
                           field_type: 'custom_text',
                           label: txt_label,
                           label_in_portal: txt_label,
                           description: '',
                           required: false,
                           required_for_closure: false,
                           visible_in_portal: true,
                           editable_in_portal: true,
                           required_in_portal: false,
                           visible_in_approvals_page: true,
                           id: nil,
                           action: 'create'
                          }
        @default_fields.push(txt_field_hash)

        put :update, params: { jsonData: fix_fields_sequence(@default_fields).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        dd_field = @account.ticket_fields.find_by(label: dd_label)
        expect(dd_field.label).to eq(dd_label)
        expect(dd_field.field_type).to eq('custom_dropdown')
        expect(dd_field.flexifield_def_entry).to be_present
        expect(dd_field.column_name).to eq('ffs_01')
        expect(dd_field.prefered_ff_col).to eq(nil)
        txt_field = @account.ticket_fields.find_by(label: txt_label)
        expect(txt_field.label).to eq(txt_label)
        expect(txt_field.field_type).to eq('custom_text')
        expect(txt_field.flexifield_def_entry).not_to be_present
        expect(txt_field.prefered_ff_col).to be_present
        expect(txt_field.prefered_ff_col).to eq('ctf_01')
      end

      it 'Should allow creating new text fields upto the old limit of 80' do
        fields_arr = []
        Import::CustomField::CHAR_DROP_DOWN_LIMIT.times do |count|
          label = "new_tf_#{Faker::Name.name.parameterize('_')}_#{count}"
          fields_arr << {
                          type: 'text',
                          field_type: 'custom_text',
                          label: label,
                          label_in_portal: label,
                          description: '',
                          required: false,
                          required_for_closure: false,
                          visible_in_portal: true,
                          editable_in_portal: true,
                          required_in_portal: false,
                          visible_in_approvals_page: true,
                          id: nil,
                          action: 'create'
                        }
        end
        put :update, params: { jsonData: fix_fields_sequence(@default_fields.push(*fields_arr)).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        text_fields = @account.ticket_fields.all_custom_fields.select { |x| x.field_type.eql?('custom_text') }
        expect(text_fields.count).to eq(Import::CustomField::CHAR_DROP_DOWN_LIMIT)
        column_names = text_fields.map(&:field_column_name).reject(&:blank?)
        expect(column_names).not_to be_empty
      end
    end

    context 'PicklistValues Cache' do
      def clear_fields_and_picklists_cache(account = @account)
        account.clear_picklists_cache
        account.clear_ticket_fields_from_cache
        account.clear_all_ticket_custom_fields
      end

      before_all do
        @account.ticket_fields.custom_fields.destroy_all
        clear_fields_and_picklists_cache
        @account.clear_cache_ticket_picklists!
      end

      before(:each) do
        clear_fields_and_picklists_cache
        @account.enable_cache_ticket_picklists!
      end

      after(:each) do
        @account.clear_cache_ticket_picklists!
      end

      it 'ticket_picklist_data_from_cache should have choices data of a dropdown field' do
        dd_label = "new_tf_#{Faker::Name.name}"
        choice = SecureRandom.hex(10)
        field_choices = [
          { 'label' => 'Freshdesk', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Freshservice', 'position' => '0', 'nested_options' => []},
          { 'label' => choice, 'position' => '0', 'nested_options' => []}
        ]
        pv_attr = [{'value' => 'Freshdesk'}, {'value' => 'Freshservice'}, {'value' => choice}]
        dropdown_field_hash = { type: 'dropdown',
                                field_type: 'custom_dropdown',
                                label: dd_label,
                                label_in_portal: dd_label,
                                description: '',
                                required: false,
                                required_for_closure: false,
                                visible_in_portal: true,
                                editable_in_portal: true,
                                required_in_portal: false,
                                visible_in_approvals_page: true,
                                id: nil,
                                choices: field_choices,
                                picklist_values_attributes: pv_attr,
                                levels: nil,
                                action: 'create'
                              }
        @default_fields.push(dropdown_field_hash)
        put :update, params: { jsonData: @default_fields.to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        dd_field = @account.ticket_fields.find_by(label: dd_label)
        expect(dd_field.level1_choices).not_to be_empty
        dd_field.level1_choices.first.should be_an_instance_of(Helpdesk::FieldChoice)
        expect(dd_field.level1_choices.map(&:value)).to include(choice)
      end

      it 'ticket_picklist_data_from_cache should have choices data of a nested field' do
        labels = %w(Nationality Player)
        choice = SecureRandom.hex(10)
        field_choices = [
          { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
            { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
            { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
            { 'label' => choice, 'position' => '0', 'nested_options' => []}
          ] },
          { 'label' => 'England', 'position' => '0', 'nested_options' => [
            { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
            { 'label' => 'Stuart Broad', 'position' => '0', 'nested_options' => []},
            { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
          ] }
        ]
        pv_attr = [{'value' => 'Jacques Kallis'}, {'value' => 'AB De Villiers'}, {'value' => choice}]
        put :update, params: { jsonData: @default_fields.push(fetch_default_value_for_field({
                                                                                    field_type: 'nested_field',
                                                                                    label: labels[0],
                                                                                    label_in_portal: labels[0],
                                                                                    choices: field_choices,
                                                                                    picklist_values_attributes: pv_attr,
                                                                                    levels: [{ label: labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                                                              id: nil, position: 4, type: 'dropdown', action: 'create' }]
                                                                                    })
                                                    ).to_json }
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        nested_field = @account.ticket_fields.find_by(label: labels[0])
        expect(nested_field.level1_choices).not_to be_empty
        clear_fields_and_picklists_cache(Account.current)
        expect(nested_field.level1_choices.first.custom_translatable?).to eq(true)
        nested_field.level1_choices.first.should be_an_instance_of(Helpdesk::FieldChoice)
        expect(nested_field.level1_choices.first.pickable&.id).to eq(nested_field.id)
        expect(nested_field.level1_choices.first&.id).to eq(nested_field.level1_choices.first.id)
        nested_field.level1_choices.first.should be_an_instance_of(Helpdesk::FieldChoice)
        expect(nested_field.choices.flatten).to include(choice)
      end

      it 'category_picklists_from_cache should have choices data of category field' do
        category_field = @account.ticket_fields.category_field
        category_field.picklist_values.destroy_all if category_field
        @default_fields.reject! { |x| x[:field_type].eql?('default_category') }
        choice = SecureRandom.hex(10)
        ticket_field_mapping
        field_choices = [
          { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
            { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
            { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
            { 'label' => choice, 'position' => '0', 'nested_options' => []}
          ] },
          { 'label' => 'England', 'position' => '0', 'nested_options' => [
            { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
            { 'label' => 'Stuart Broad', 'position' => '0', 'nested_options' => []},
            { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
          ] }
        ]
        put :update, params: { jsonData: @default_fields.push({ field_type: 'default_category',
                                                      id: category_field.id,
                                                      name: category_field.name,
                                                      label: category_field.label,
                                                      label_in_portal: category_field.label_in_portal,
                                                      description: category_field.description,
                                                      position: category_field.position,
                                                      state: category_field.state,
                                                      required: false,
                                                      required_for_closure: false,
                                                      visible_in_portal: true,
                                                      editable_in_portal: true,
                                                      required_in_portal: false,
                                                      choices: field_choices,
                                                      levels: category_field.levels,
                                                      field_options: category_field.field_options,
                                                      type: category_field.field_type,
                                                      action: 'edit' }).to_json }
        category_field.reload
        expect(flash[:notice]).to eq(I18n.t('flash.custom_fields.update.success'))
        expect(@account.category_field_choices).not_to be_empty
        @account.category_field_choices.first.should be_an_instance_of(Helpdesk::FieldChoice)
        expect(@account.category_field_choices.first.sub_picklist_values).not_to be_empty
        @account.category_field_choices.first.sub_picklist_values.first.should be_an_instance_of(Helpdesk::FieldChoice)
        expect(@account.category_field_choices.first.sub_picklist_values.map(&:value)).to include(choice)
        expect(@account.category_field_choices.first.choices).not_to be_empty
        expect(@account.category_field_choices.first.custom_translatable?).to eq(true)
      end
    end

    describe "ESM enabled Account Scenario" do
      before_all do
        Account.fetch_by_id(@account.id).make_current
        @account = Account.current
        @dep_cust_field = create_dependent_custom_field(%w(test_custom_country test_custom_state test_custom_city))
        @account.ticket_fields.all_custom_fields.destroy_all
        @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
        @primary_ws = Workspace.primary_workspace
        @it_ws = create_workspaces()
        @primary_ws.make_current
      end

      before(:each) do
        allow_any_instance_of(User).to receive(:user_workspaces).with(:view_admin).and_return(@account.workspaces)
        allow_any_instance_of(TicketFieldsController).to receive(:allowed_to_access?).and_return(true)
      end

      after(:each) do
        clear_cache
      end

      it 'category field new choices update - update_category_values endpoint - ESM - only first level present' do

        @global_ws.make_current
        choice = Faker::Lorem.word
        choices = [
                    {
                      'label' => choice, 'value' => choice, 'choice_enabled' => false, 'nested_options' => []
                    }
                  ]
        put :update_category_values, params: { choices: ActiveSupport::JSON.encode(choices), form_type: 'ticket', workspace_id: @global_ws.display_id }, format: :js
        expect(@account.category_picklist_values.reload.map(&:value)).to include(choice)
      end

      it 'category field new choices update - update_category_values endpoint - ESM - first and second level present' do

        @global_ws.make_current
        level1choice, level2choice = Faker::Lorem.word, Faker::Lorem.word
        choices = [
                    {
                      'label' => level1choice, 'value' => level1choice, 'choice_enabled' => false, 'nested_options' => [{
                        'label' => level2choice, 'value' => level2choice, 'choice_enabled' => false, 'nested_options' => []}
                      ]
                    }
                  ]
        put :update_category_values, params: { choices: ActiveSupport::JSON.encode(choices), form_type: 'ticket', workspace_id: @global_ws.display_id }, format: :js
        expect(@account.category_picklist_values.reload.map(&:value)).to include(level1choice)
      end

      it 'category field new choices update - update_category_values endpoint - ESM - all levels present' do

        @global_ws.make_current
        level1choice, level2choice, level3choice = Faker::Lorem.word, Faker::Lorem.word, Faker::Lorem.word
        choices = [
                    {
                      'label' => level1choice, 'value' => level1choice, 'choice_enabled' => true, 'nested_options' => [{
                        'label' => level2choice, 'value' => level2choice, 'choice_enabled' => true, 'nested_options' => [
                            {'label' => level3choice, 'value' => level3choice, 'choice_enabled' => true, 'nested_options' => []}
                          ]}
                        ]
                    }
                  ]
        put :update_category_values, params: { choices: ActiveSupport::JSON.encode(choices), form_type: 'ticket' }, format: :js
        expect(@account.category_picklist_values.reload.map(&:value)).to include(level1choice)
      end

      it 'category field new choices update - update endpoint - ESM' do
        begin

          @global_ws.make_current
          labels = %w(Category Sub-Category Item)
          field_choices = [
                            {
                              'label' => 'TestNewHardware', 'value' => 'TestNewHardware1', 'choice_enabled' => true, 'nested_options' => [{
                                'label' => 'TestNewComputer', 'value' => 'TestNewComputer', 'choice_enabled' => true, 'nested_options' => [
                                  {'label' => 'TestNewMac', 'value' => 'TestNewMac', 'choice_enabled' => true, 'nested_options' => []},
                                  {'label' => 'TestNewWindows', 'value' => 'TestNewWindows', 'choice_enabled' => true, 'nested_options' => []}
                                ]}
                              ]
                            }
                          ]
          put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                                                      type: 'dropdown',
                                                                                      field_type: 'default_category',
                                                                                      label: labels[0],
                                                                                      label_in_portal: labels[0],
                                                                                      description: '',
                                                                                      required: false,
                                                                                      required_for_closure: false,
                                                                                      visible_in_portal: true,
                                                                                      editable_in_portal: true,
                                                                                      required_in_portal: false,
                                                                                      visible_in_approvals_page: true,
                                                                                      id: nil,
                                                                                      choices: field_choices,
                                                                                      levels: [
                                                                                                { label:labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                                                                  id: nil, position: 4, type: 'dropdown', action: 'edit' },
                                                                                                { label:labels[2], label_in_portal: labels[2], description: '', level: 3,
                                                                                                  id: nil, position: 4, type: 'dropdown', action: 'edit' },
                                                                                              ],
                                                                                      action: 'edit'
                                                                                    })).to_json }
          pl_values = @account.category_picklist_values.reload
          first_level = pl_values.detect { |x| x.value == 'TestNewHardware' }
          expect(first_level).to be_present
          second_level = first_level.sub_picklist_values.detect { |x| x.value == 'TestNewComputer' }
          expect(second_level).to be_present
          expect(second_level.sub_picklist_values.map(&:value)).to include('TestNewMac')
        end
      end

      it 'category field creation - ESM' do
        begin

          @global_ws.make_current
          @account.ticket_fields.find_by(name: 'category').destroy
          @account.features.default_category.destroy
          labels = %w(Category Sub-Category Item)
          default_fields_copy = @default_fields.dup
          default_fields_copy.delete_if { |field| field[:name] == 'category' }
          put :update, params: { jsonData: fix_fields_sequence(default_fields_copy.push({
                                                                                          name: 'category',
                                                                                          field_type: 'default_category',
                                                                                          label: labels[0],
                                                                                          label_in_portal: labels[0],
                                                                                          description: '',
                                                                                          required: false,
                                                                                          required_for_closure: false,
                                                                                          visible_in_portal: true,
                                                                                          editable_in_portal: true,
                                                                                          required_in_portal: false,
                                                                                          visible_in_approvals_page: true,
                                                                                          levels: [
                                                                                                    { label:labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                                                                      id: nil, position: 4, type: 'dropdown', action: 'create', name: 'sub_category' },
                                                                                                    { label:labels[2], label_in_portal: labels[2], description: '', level: 3,
                                                                                                      id: nil, position: 4, type: 'dropdown', action: 'create', name: 'item_category' },
                                                                                                  ],
                                                                                          action: 'create'
                                                                                        })).to_json }

          pl_values = @account.category_picklist_values.reload
          expect(pl_values).to be_present
        end
      end

      it "should edit a custom dropdown field - ESM - edit existing choice" do
        begin

          @global_ws.make_current
          ticket_drop_field = create_custom_field_dropdown(Faker::Lorem.word, %w(India Australia England), true, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          picklist_choices = ticket_drop_field.reload.picklist_values
          pv_attr = picklist_choices.collect { |fld| {'value' => fld.value, 'id' => fld.id } }
          pv_choices = picklist_choices.collect { |fld| [fld.value, fld.id.to_s] }
          edit_choice_id = pv_attr.last['id']
          edited_choice = Faker::Lorem.word
          pv_attr.reject! { |x| x['id'] == edit_choice_id }
          pv_choices.reject! { |x| x.last == edit_choice_id.to_s }
          pv_attr.push({ 'value' => edited_choice, 'id' => edit_choice_id, 'choice_enabled' => true })
          pv_choices.push([edited_choice, edit_choice_id.to_s])
          create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
          put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                                                      id: ticket_drop_field.id,
                                                                                      type: 'dropdown',
                                                                                      field_type: 'custom_dropdown',
                                                                                      label: ticket_drop_field.label,
                                                                                      label_in_portal: ticket_drop_field.label,
                                                                                      description: '',
                                                                                      required: false,
                                                                                      required_for_closure: false,
                                                                                      visible_in_portal: true,
                                                                                      editable_in_portal: true,
                                                                                      required_in_portal: false,
                                                                                      visible_in_approvals_page: true,
                                                                                      choices: pv_choices,
                                                                                      picklist_values_attributes: pv_attr,
                                                                                      levels: nil,
                                                                                      action: 'edit'
                                                                                    })).to_json,
                                workspace_id: @global_ws.display_id
                              }
          expect(ticket_drop_field.reload.picklist_values.map(&:value)).to include(edited_choice)
        ensure
          ticket_drop_field.destroy
        end
      end

      it "should edit a custom dropdown field - ESM - add new choice" do
        begin

          @global_ws.make_current
          ticket_drop_field = create_custom_field_dropdown(Faker::Lorem.word, %w(India Australia England), true, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          picklist_choices = ticket_drop_field.reload.picklist_values
          pv_attr = picklist_choices.collect { |fld| {'value' => fld.value, 'id' => fld.id } }
          pv_choices = picklist_choices.collect { |fld| [fld.value, fld.id.to_s] }
          new_choice = Faker::Lorem.word
          pv_attr.push({ 'value' => new_choice, 'choice_enabled' => false, 'new_added_choice' => true })
          pv_choices.push([new_choice, '0'])
          create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
          put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                                                      id: ticket_drop_field.id,
                                                                                      type: 'dropdown',
                                                                                      field_type: 'custom_dropdown',
                                                                                      label: ticket_drop_field.label,
                                                                                      label_in_portal: ticket_drop_field.label,
                                                                                      description: '',
                                                                                      required: false,
                                                                                      required_for_closure: false,
                                                                                      visible_in_portal: true,
                                                                                      editable_in_portal: true,
                                                                                      required_in_portal: false,
                                                                                      visible_in_approvals_page: true,
                                                                                      choices: pv_choices,
                                                                                      picklist_values_attributes: pv_attr,
                                                                                      levels: nil,
                                                                                      action: 'edit'
                                                                                    })).to_json,
                                workspace_id: @global_ws.display_id
                              }
          expect(ticket_drop_field.reload.picklist_values.reload.map(&:value)).to include(new_choice)
        ensure
          ticket_drop_field.destroy
        end
      end

      it 'should edit default_status field - ESM - add new choice' do

        @global_ws.make_current
        status_field = @default_fields.detect { |field| field[:field_type] == 'default_status' }
        status_field.merge!({ action: 'edit', type: 'dropdown' })
        new_status_choice = Faker::Lorem.word
        status_field[:choices].push({
                                      status_id: 0,
                                      name: new_status_choice,
                                      customer_display_name: new_status_choice,
                                      stop_sla_timer: true,
                                      deleted: false,
                                      'choice_enabled' => true,
                                      'new_added_choice' => true
                                    })
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
        put :update, params: { jsonData: @default_fields.to_json, workspace_id: @global_ws.display_id }
        status_field = @account.ticket_fields.find_by(name: 'status')
        Helpdesk::TicketStatus.clear_statuses_cache
        Account.current.remove_instance_variable(:@ticket_status_values_from_cache)
        expect(status_field.choices.map { |x| x[0] }).to include(new_status_choice)
      end

      it 'status field should return enabled value in admin page choices' do

        status_hash = Helpdesk::TicketStatus.statuses_list(@account)
        expect(status_hash.first.key?(:choice_enabled)).to eq(true)
        status_field = Account.current.ticket_fields.status_field.first
        status_field.safe_send(:collect_enabled_choices)
        status_field.added_choices = []
        status_field.enabled_choices = []
        @primary_ws.make_current
        status_field.safe_send(:collect_enabled_choices)
      end
      it 'custom dropdown field should return enabled value in admin page choices' do

        @global_ws.make_current
        ticket_drop_field = create_multiselect_dropdown_field(%w(India Australia England), Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        ticket_drop_field.should be_an_instance_of(Helpdesk::TicketField)
        ticket_drop_field.picklist_values.size.should be_eql(3)
        ticket_drop_field.ws_picklist_values.size.should be_eql(3)
        expect(ticket_drop_field.choices(nil, true)[0][3]).to eq(true)
        ticket_drop_field.added_choices = ['India']
        ticket_drop_field.enabled_choices = %w(India England Australia)
        ticket_drop_field.safe_send(:collect_enabled_choices)
        @primary_ws.make_current
        ticket_drop_field.ws_picklist_values.size.should be_eql(3)
        ticket_drop_field.enabled_choices = %w(India England)
        ticket_drop_field.safe_send(:collect_enabled_choices)
        sorted_choices = ticket_drop_field.choices(nil, true).sort_by { |c| c[2] }
        expect(sorted_choices[1][3]).to eq(false)
        ticket_drop_field.ws_picklist_values.size.should be_eql(3)
        ticket_drop_field.added_choices = ['England']
        ticket_drop_field.enabled_choices = %w(India Australia)
        ticket_drop_field.safe_send(:collect_enabled_choices)
        sorted_choices = ticket_drop_field.choices(nil, true).sort_by { |c| c[2] }
        expect(sorted_choices[1][3]).to eq(true)
      end
      it 'custom dependent field should be created in new format' do

        @global_ws.make_current
        options = {}
        options[:field_choices] = [
          { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
            { 'label' => 'New South Wales',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
            { 'label' => 'Queensland',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
          ] },
          { 'label' => 'USA', 'position' => '0', 'nested_options' => [
            { 'label' => 'California',
              'position' => '0',
              'nested_options' =>
              [
                { 'label' => 'Burlingame', 'position' => '0' },
                { 'label' => 'Los Angeles', 'position' => '0' }
              ] },
            { 'label' => 'Texas',
              'position' => '0',
              'nested_options' =>
              [
                { 'label' => 'Houston', 'position' => '0' },
                { 'label' => 'Dallas', 'position' => '0' }
              ] }
          ] }
        ]
        dependent_fields = %w(test_custom_country test_custom_state test_custom_city)
        dependent_tkt_field = create_dependent_custom_field(dependent_fields, options, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        dependent_tkt_field.should be_an_instance_of(Helpdesk::TicketField)
      end
      it 'global custom dependent field changes should be pushed to central with prefered_ff_col' do

        @global_ws.make_current
        options = {}
        options[:field_choices] = [
          { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
            { 'label' => 'New South Wales',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
            { 'label' => 'Queensland',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
          ] },
          { 'label' => 'USA', 'position' => '0', 'nested_options' => [
            { 'label' => 'California',
              'position' => '0',
              'nested_options' =>
              [
                { 'label' => 'Burlingame', 'position' => '0' },
                { 'label' => 'Los Angeles', 'position' => '0' }
              ] },
            { 'label' => 'Texas',
              'position' => '0',
              'nested_options' =>
              [
                { 'label' => 'Houston', 'position' => '0' },
                { 'label' => 'Dallas', 'position' => '0' }
              ] }
          ] }
        ]
        dependent_fields = %w(test_service_1 test_service_2 test_service_3)
        allow_any_instance_of(Helpdesk::NestedTicketField).to receive(:workspace).and_return(@global_ws)
        dependent_tkt_field = create_dependent_custom_field(dependent_fields, options, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        jobs = Sidekiq::Worker.jobs.select { |job| job["args"][0].dig("params", "payload_type") == "nested_ticket_field_create" }
        level2_cental_params = jobs[0]["args"][0]["params"]
        level3_cental_params = jobs[1]["args"][0]["params"]
        Rails.logger.info("dependent_tkt_field - #{dependent_tkt_field.inspect}")
        Rails.logger.info("level2_cental_params - #{level2_cental_params.inspect}")
        puts "dependent_tkt_field - #{dependent_tkt_field.inspect}"
        puts "level2_cental_params - #{level2_cental_params.inspect}"
        expect(level2_cental_params["central_properties"]["column_name"]).to eq(dependent_tkt_field.nested_levels[0][:prefered_ff_col])
        expect(level3_cental_params["central_properties"]["column_name"]).to eq(dependent_tkt_field.nested_levels[1][:prefered_ff_col])
      ensure
        dependent_tkt_field&.destroy!
      end
      it 'local custom dependent field changes should be pushed to central with flexifield entry' do

        allow_any_instance_of(Helpdesk::TicketField).to receive(:run_through_picklists).and_return(true)
        @primary_ws.make_current
        Helpdesk::NestedTicketField.delete_all
        FlexifieldDefEntry.delete_all
        options = {}
        options[:field_choices] = [
          { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
            { 'label' => 'New South Wales',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
            { 'label' => 'Queensland',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
          ] },
          { 'label' => 'USA', 'position' => '0', 'nested_options' => [
            { 'label' => 'California',
              'position' => '0',
              'nested_options' =>
              [
                { 'label' => 'Burlingame', 'position' => '0' },
                { 'label' => 'Los Angeles', 'position' => '0' }
              ] },
            { 'label' => 'Texas',
              'position' => '0',
              'nested_options' =>
              [
                { 'label' => 'Houston', 'position' => '0' },
                { 'label' => 'Dallas', 'position' => '0' }
              ] }
          ] }
        ]
        dependent_fields = %w(test_local_service_1 test_local_service_2 test_local_service_3)
        allow(Workspace).to receive(:current).and_return(@primary_ws)
        dependent_tkt_field = create_dependent_custom_field(dependent_fields, options, @primary_ws.display_id)
        jobs = Sidekiq::Worker.jobs.select { |job| job["args"][0].dig("params", "payload_type") == "nested_ticket_field_create" }
        level2_cental_params = jobs[0]["args"][0]["params"]
        expect(level2_cental_params["central_properties"]["column_name"]).to eq('ffs_02')
        expect(level2_cental_params["central_properties"]["name"]).to eq("test_local_service_2_#{@account.id}")
      ensure
        dependent_tkt_field&.destroy!
      end
      it 'category dependent field cases with esm' do

        @global_ws.make_current
        dependent_tkt_field = Account.current.ticket_fields.category_field
        # create new choices
        choices = dependent_tkt_field.nested_choices_hash.map { |x| x.deep_stringify_keys! }
        choices = choices.push(
          { 'label' => 'Australia', 'position' => '0', 'nested_options' => [
            { 'label' => 'New South Wales',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Sydney', 'position' => '0' }] },
            { 'label' => 'Queensland',
              'position' => '0',
              'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] }
          ] }
        )
        test_object = Object.new
        test_object.extend(CustomFieldValue)
        test_object.send(:run_through_picklists, choices, Account.current.category_picklist_values, Account.current, true)
        choices = dependent_tkt_field.nested_choices_hash.map { |x| x.deep_stringify_keys! }
        # add nested level choice
        choices[0]['nested_options'] = [{ 'label' => 'Sydney', 'position' => '0' }]
        dependent_tkt_field.run_through_picklists(choices, Account.current.category_picklist_values, dependent_tkt_field, true)
        choices[0]['nested_options'].push({ 'label' => 'cal', 'position' => '0' , 'nested_options' => [{ 'label' => 'Brisbane', 'position' => '0' }] })
        dependent_tkt_field.run_through_picklists(choices, Account.current.category_picklist_values, dependent_tkt_field, true)
        choices = choices.push(
          { 'label' => 'USA', 'position' => '0', 'nested_options' => [
            { 'label' => 'California',
              'position' => '0',
              'nested_options' =>
              [
                { 'label' => 'Burlingame', 'position' => '0' },
                { 'label' => 'Los Angeles', 'position' => '0' }
              ] }
            ] }
        )
        dependent_tkt_field.run_through_picklists(choices, Account.current.category_picklist_values, dependent_tkt_field, true)
        dependent_tkt_field.should be_an_instance_of(Helpdesk::TicketField)
        @primary_ws.make_current
        # it return without processing
        dependent_tkt_field.safe_send(:collect_nested_enabled_choices)
        dependent_tkt_field.added_choices = { 'Australia' => { added: true, 'Queensland' => { added: true }},  'Hardware' => { added: false, 'Computer' => { added: true }}, 'Other' => { added: false}}
        dependent_tkt_field.enabled_choices = {'Australia' => { enabled: true, 'New South Wales' => { enabled: true }, 'Sydney' => { enabled: false }}, 'Hardware' => { enabled: true, 'Computer' => { enabled: false }}, 'Other' => { enabled: false}}
        dependent_tkt_field.safe_send(:collect_nested_enabled_choices)
        dependent_tkt_field.safe_send(:nested_field_all_picklist_ids)
        @dep_cust_field.safe_send(:create_global_field_choice_mapping)
        @dep_cust_field.safe_send(:nested_field_all_choices)
        @dep_cust_field.safe_send(:nested_field_all_picklist_ids)
        dependent_chn_field = Account.current.change_fields.category_field
        chn_mapping = dependent_chn_field.safe_send(:choice_mapping_for_ws, @primary_ws)
        tk_mapping = dependent_tkt_field.safe_send(:choice_mapping_for_ws, @primary_ws)
        tk_mapping.should be_eql(chn_mapping)
        dependent_chn_field.safe_send(:clear_picklists_from_hash, [Account.current.category_picklist_values.last.display_id + 1], Account.current.category_picklist_values)
        # Delete choices
        choices = dependent_tkt_field.nested_choices_hash.map { |x| x.deep_stringify_keys! }
        # delete sub level
        choices.first.delete('nested_options')
        dependent_tkt_field.run_through_picklists(choices, Account.current.category_picklist_values, dependent_tkt_field, true)
        # Delete all choices
        choices.first['_destroy'] = 1
        dependent_tkt_field.run_through_picklists(choices, Account.current.category_picklist_values, dependent_tkt_field, true)
        test_object = Object.new
        test_object.extend(Itil::FieldTemplateHelperMethods)
        test_object.safe_send(:form_fields)
        allow(dependent_tkt_field).to receive(:id).and_return(nil)
        dependent_tkt_field.run_through_picklists(choices, Account.current.category_picklist_values, dependent_tkt_field, true)
        Account.current.category_picklist_values.first.safe_send(:choice_field)
      end

      it 'should return Ticket cache fields' do
        @account.ticket_fields.custom_fields.destroy_all

        # global workspace cache
        @global_ws.make_current
        create_multiselect_dropdown_field(%w(India Australia England), Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        create_ticket_field_mapping(@account.id, { workspace_id: @global_ws.display_id })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace.current.display_id)
        Helpdesk::TicketSource.where(account_id: Account.current.id).ticket_sources.delete_all
        Workspace.current.clear_ticket_sources_from_cache
        cache_list = %w(custom_dropdown_fields_from_cache ticket_multi_select_fields_from_cache all_ticket_custom_fields ticket_sources_from_cache all_ticket_fields_from_cache memoized_all_ticket_fields_by_name memoized_all_ticket_multi_select_fields active_ticket_fields_from_cache flexifields_with_ticket_fields_from_cache)
        cache_list.each { |cache_key| Workspace.current.safe_send(cache_key) }
        Workspace.current.clear_all_ticket_custom_fields
        Workspace.current.remove_instance_variable('@custom_multiselect_dropdown_choices_hash') if Workspace.current.instance_variable_defined?('@custom_multiselect_dropdown_choices_hash')
        Workspace.current.custom_multiselect_dropdown_choices_hash
        multi_select_fields = Workspace.current.custom_multiselect_dropdown_choices_hash # fields from instance variable
        ticket_fields = Workspace.current.ticket_fields_from_cache
        Workspace.current.clear_ticket_fields_from_cache
        expect(ticket_fields.length).to eq(Workspace.current.ticket_fields.length)
        expect(multi_select_fields.length).should_not be_nil
      end

      it 'should return Ticket lookup cache fields' do
        @account.ticket_fields.custom_fields.destroy_all

        # global workspace cache
        @global_ws.make_current
        lookup_field = create_lookup_field(Workspace.current.display_id)
        multi_lookup_field = create_multi_lookup_field(Workspace.current.display_id)
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
        Workspace.current.clear_ticket_fields_from_cache
        instance_variables_to_clear = %w(@ticket_fields_from_cache @active_ticket_fields_from_cache @load_ticket_fields_from_cache)
        instance_variables_to_clear.each do |inst_var|
          Workspace.current.remove_instance_variable(inst_var) if Workspace.current.instance_variable_defined?(inst_var)
        end
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace.current.display_id)
        custom_lookup_fields = Workspace.current.memoized_ticket_lookup_fields
        multi_lookup_fields = Workspace.current.memoized_ticket_multi_lookup_fields
        all_lookup_fields = Workspace.current.all_ticket_lookup_fields
        expect(custom_lookup_fields[lookup_field.name]).to be_present
        expect(multi_lookup_fields[multi_lookup_field.name]).to be_present
        expect(all_lookup_fields[lookup_field.name]).to be_present
        expect(all_lookup_fields[multi_lookup_field.name]).to be_present
      ensure
        Workspace.current.clear_ticket_fields_from_cache
        Workspace.current.clear_all_ticket_custom_fields
      end

      it 'Should allow creating date fields - ESM enabled' do
        @account.ticket_fields.custom_fields.destroy_all

        @primary_ws.make_current
        create_date_field({workspace_id: @primary_ws.display_id})
        create_global_date_field
        create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace.current.display_id)
        key = MemcacheKeys.multi_key(:ticket_date_column_to_config, Account.current.id, @primary_ws.display_id)
        MemcacheKeys.delete_from_cache(key)
        Workspace.current.clear_ticket_fields_from_cache
        Workspace.current.clear_all_ticket_custom_fields
        Workspace.current.ticket_date_fields_column_to_config_from_cache
      end

      it 'Should return nested fields in all_ticket_fields cache - ESM enabled' do
        @account.ticket_fields.custom_fields.destroy_all
        @primary_ws.make_current
        create_ticket_nested_field({workspace_id: @primary_ws.display_id})

        create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace.current.display_id)
        Workspace.current.clear_ticket_fields_from_cache
        Workspace.current.clear_all_ticket_custom_fields
        Workspace.current.all_ticket_fields_from_cache
        Workspace.current.memoized_all_ticket_fields_by_name
      end

      it 'should return latest version timestamp' do

        @primary_ws.make_current
        Workspace.current.clear_ticket_fields_from_cache
        Workspace.current.clear_all_ticket_custom_fields
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace.current.display_id)
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        ticket_fields = Workspace.current.ticket_fields_from_cache
        expect(Workspace.current.ticket_fields.length).to eq(Workspace.current.ticket_fields.length)
      end

      it 'should return Ticket cache fields without archived fields' do
        @account.ticket_fields.custom_fields.destroy_all
        # global workspace cache
        @global_ws.make_current

        fields = []
        fields << create_multiselect_dropdown_field(%w(India Australia England), @global_ws.display_id)
        fields.concat(create_ticket_nested_field({workspace_id: @global_ws.display_id}))
        fields.each do |field|
          field.workspace_id = @global_ws.display_id unless field.workspace_id
          field.state = Helpdesk::TicketField::FIELD_STATES[:archived]
          field.save
        end

        create_ticket_field_mapping(@account.id, { workspace_id: @global_ws.display_id })
        Workspace.current.clear_ticket_fields_from_cache
        Workspace.current.clear_all_ticket_custom_fields
        Workspace.current.clear_ticket_multi_select_fields_from_cache
        instance_variables_to_clear = %w(@all_ticket_custom_fields @ticket_fields_from_cache @active_ticket_fields_from_cache @load_ticket_fields_from_cache @flexifield_names_from_cache @ticket_multi_select_fields_from_cache)
        instance_variables_to_clear.each do |inst_var|
          Workspace.current.remove_instance_variable(inst_var) if Workspace.current.instance_variable_defined?(inst_var)
        end
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace.current.display_id)
        fields_string = Workspace.current.active_ticket_fields_from_cache.to_s
        cache_list = %w(custom_dropdown_fields_from_cache ticket_multi_select_fields_from_cache all_ticket_custom_fields flexifields_with_ticket_fields_from_cache flexifields_names_from_cache memoized_all_ticket_multi_select_fields memoized_non_filterable_ticket_fields_by_name)
        cache_list.each do |cache_key|
          fields_string << Workspace.current.safe_send(cache_key, exclude_archived: true).to_s
        end
        archived_field_names = Workspace.current.ticket_fields.where(state: 2).map(&:name)
        expect(fields_string.match(Regexp.new(archived_field_names.join("|")))).to be_nil
      ensure
        Workspace.current.clear_ticket_fields_from_cache
        Workspace.current.clear_all_ticket_custom_fields
      end

      it 'should return respective choices for given level' do
        @global_ws.make_current
        nested_field = create_ticket_nested_field( { workspace_id: Workspace.current.id, labels: %w[level1 level2 level3] } )
        create_ticket_field_mapping(@account.id, { workspace_id: @global_ws.display_id })
        tkt_fld = nested_field.first
        tkt_fld.push_nested_fields_to_central
        expect(tkt_fld.nested_choice_hash_by_level(2).first.keys).to eq([:id, :display_id, :value, :label, :position, :choice_enabled, :nested_options, :parent_choice_display_id])
      ensure
        tkt_fld&.destroy!
      end

      it 'should return Ticket cache lookup fields without archived fields' do
        @account.ticket_fields.custom_fields.destroy_all

        # global workspace cache
        @global_ws.make_current
        fields = []
        fields << create_lookup_field(@primary_ws.display_id)
        fields << create_multi_lookup_field(@primary_ws.display_id)
        fields.each do |field|
          field.state = Helpdesk::TicketField::FIELD_STATES[:archived]
          field.save
        end
        create_ticket_field_mapping(@account.id, { workspace_id: @global_ws.display_id })
        Workspace.current.clear_ticket_fields_from_cache
        instance_variables_to_clear = %w(@ticket_fields_from_cache @active_ticket_fields_from_cache @load_ticket_fields_from_cache @memoized_archived_ticket_fields @memoized_archived_ticket_fields_by_column_name)
        instance_variables_to_clear.each do |inst_var|
          Workspace.current.remove_instance_variable(inst_var) if Workspace.current.instance_variable_defined?(inst_var)
        end
        Workspace.current.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace.current.display_id)
        cache_list = %w(memoized_ticket_lookup_fields memoized_ticket_multi_lookup_fields all_ticket_lookup_fields)
        fields_string = ''
        cache_list.each do |cahce_key|
          fields_string << Workspace.current.safe_send(cahce_key, exclude_archived: true).to_s
        end
        archived_field_names = Workspace.current.ticket_fields.where(state: 2).map(&:name)
        expect(fields_string.match(Regexp.new(archived_field_names.join("|"))).size).to be_eql(1)
        fields.each do |custom_field|
          (Workspace.current.memoized_archived_ticket_fields&.key?(custom_field.name)).should be_falsey
          (Workspace.current.memoized_archived_ticket_fields_by_column_name&.key?(custom_field.column_name || custom_field.prefered_ff_col)).should be_falsey
        end
        fields.each do |custom_field|
          (Workspace.current.memoized_archived_ticket_fields&.key?(custom_field.name)).should be_falsey
          (Workspace.current.memoized_archived_ticket_fields_by_column_name&.key?(custom_field.column_name || custom_field.prefered_ff_col)).should be_falsey
        end
      ensure
        Workspace.current.clear_ticket_fields_from_cache
        Workspace.current.clear_all_ticket_custom_fields
      end

      it 'should return invoke flexifields_with_ticket_fields_from_cache without field object' do
        @account.ticket_fields.custom_fields.destroy_all
        # global workspace cache
        @global_ws.make_current
        fields = create_ticket_nested_field({workspace_id: Workspace.current.id})

        create_ticket_field_mapping(@account.id, { workspace_id: @global_ws.display_id })
        fields.each { |field| field.delete }
        Workspace.current.clear_ticket_fields_from_cache
        flexifields_with_ticket_fields = Workspace.current.flexifields_with_ticket_fields_from_cache
        expect(flexifields_with_ticket_fields.to_s).not_to include(fields.first.name)
      ensure
        Workspace.current.clear_ticket_fields_from_cache
        Workspace.current.clear_all_ticket_custom_fields
      end

      it "should create a custom dropdown field in esm use case" do
        begin
          @global_ws.make_current
          label = Faker::Lorem.characters(number: 10)
          field_choices = [%w(Freshdesk 0), %w(Freshservice 0), %w(Freshchat 0)]
          pv_attr = [{'value' => 'Freshdesk'}, {'value' => 'Freshservice'}, {'value' => 'Freshchat'}]
          put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                                                      type: 'dropdown',
                                                                                      field_type: 'custom_dropdown',
                                                                                      label: label,
                                                                                      label_in_portal: label,
                                                                                      description: '',
                                                                                      required: false,
                                                                                      required_for_closure: false,
                                                                                      visible_in_portal: true,
                                                                                      editable_in_portal: true,
                                                                                      required_in_portal: false,
                                                                                      visible_in_approvals_page: true,
                                                                                      id: nil,
                                                                                      choices: field_choices,
                                                                                      picklist_values_attributes: pv_attr,
                                                                                      levels: nil,
                                                                                      action: 'create'
                                                                                    })).to_json }
          custom_field = @account.ticket_fields.find_by(label: label)
          custom_field.should be_an_instance_of(Helpdesk::TicketField)
          custom_field.picklist_values.size.should be_eql(3)
          pl_val = custom_field.picklist_values.find_by(value: 'Freshchat')
          pl_val.should be_an_instance_of(Helpdesk::PicklistValue)
          pl_val.pickable_type.should eql('Helpdesk::TicketField')
          custom_field.field_options.dig('meta', 'visible_in_approvals_page').should be_truthy
          @primary_ws.clear_ticket_fields_from_cache
          dropdown_cache = @primary_ws.custom_dropdown_fields_from_cache
          expect(dropdown_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
          active_dropdown_cache = @primary_ws.custom_dropdown_fields_from_cache(exclude_archived: true)
          expect(active_dropdown_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
          event_fields_cache = @primary_ws.event_flexifields_with_ticket_fields_from_cache
          expect(event_fields_cache.detect { |field| field.flexifield_name.eql?(custom_field.column_name) }).to be_present
          active_event_fields_cache = @primary_ws.event_flexifields_with_ticket_fields_from_cache(exclude_archived: true)
          expect(active_event_fields_cache.detect { |field| field.flexifield_name.eql?(custom_field.column_name) }).to be_present
          def_entries_cache = @primary_ws.flexifields_with_ticket_fields_from_cache
          expect(def_entries_cache.detect { |field| field.flexifield_name.eql?(custom_field.column_name) }).to be_present
          active_def_entries_cache = @primary_ws.flexifields_with_ticket_fields_from_cache(exclude_archived: true)
          expect(active_def_entries_cache.detect { |field| field.flexifield_name.eql?(custom_field.column_name) }).to be_present
          all_custom_fields_cache = @primary_ws.all_ticket_custom_fields
          expect(all_custom_fields_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
          active_all_custom_fields_cache = @primary_ws.all_ticket_custom_fields(exclude_archived: true)
          expect(active_all_custom_fields_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
          ticket_fields_cache = @primary_ws.active_ticket_fields_from_cache
          expect(ticket_fields_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
          @primary_ws.ticket_picklists_cached_by_pickable
          @primary_ws.clear_picklists_cache
          @primary_ws.clear_ticket_fields_from_cache
          active_ticket_fields_cache = @primary_ws.active_ticket_fields_from_cache
          expect(active_ticket_fields_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
        ensure
          Workspace.current&.clear_ticket_fields_from_cache
          Workspace.current&.clear_all_ticket_custom_fields
        end
      end

      it "should create a custom dependant field in esm use case" do
        # ffs_01 and ffs_02 are created here
        begin
          @global_ws.make_current
          labels = %w(Nationality Player)
          field_choices = [
            { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
              { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
              { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
              { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
            ] },
            { 'label' => 'England', 'position' => '0', 'nested_options' => [
              { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
              { 'label' => 'Alec Stewart', 'position' => '0', 'nested_options' => []},
              { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
            ] }
          ]
          put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                                                      type: 'dropdown',
                                                                                      field_type: 'nested_field',
                                                                                      label: labels[0],
                                                                                      label_in_portal: labels[0],
                                                                                      description: '',
                                                                                      required: false,
                                                                                      required_for_closure: false,
                                                                                      visible_in_portal: true,
                                                                                      editable_in_portal: true,
                                                                                      required_in_portal: false,
                                                                                      visible_in_approvals_page: true,
                                                                                      id: nil,
                                                                                      choices: field_choices,
                                                                                      levels: [{ label:labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                                                                 id: nil, position: 4, type: 'dropdown', action: 'create' }
                                                                                      ],
                                                                                      action: 'create'
                                                                                    })).to_json }
          parent_label = @account.ticket_fields.find_by(label: labels[0])
          parent_label.should be_an_instance_of(Helpdesk::TicketField)
          parent_label.nested_ticket_fields.find_by(label: labels[1]).should be_an_instance_of(Helpdesk::NestedTicketField)
          parent_aus = parent_label.picklist_values.find_by(value: 'England')
          parent_aus.should be_an_instance_of(Helpdesk::PicklistValue)
          parent_aus.pickable_type.should eql('Helpdesk::TicketField')
          parent_aus.sub_picklist_values.find_by(value: 'Alec Stewart').should be_an_instance_of(Helpdesk::PicklistValue)
          parent_aus.sub_picklist_values.find_by(value: 'Alec Stewart').pickable_type.should eql('Helpdesk::PicklistValue')
          parent_label.field_options.dig('meta', 'visible_in_approvals_page').should be_truthy
          nested_fields_cache = @account.nested_fields_from_cache
          expect(nested_fields_cache.detect { |field| field.name.eql?(parent_label.name) }).to be_present
          active_nested_fields_cache = @account.nested_fields_from_cache(exclude_archived: true)
          expect(active_nested_fields_cache.detect { |field| field.name.eql?(parent_label.name) }).to be_present
        ensure
          Workspace.current&.clear_ticket_fields_from_cache
          Workspace.current&.clear_all_ticket_custom_fields
        end
      end

      # MI:ESM
      it "should raise an error for major incident option in form fields when incident not enabled - ESM enabled" do

        @primary_ws.make_current
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
        create_ticket_field_mapping(@account.id, { workspace_id: @primary_ws.display_id })
        Workspace.current.clear_ticket_fields_from_cache
        pv_attr = [{
                     value: "Incident",
                     choice_enabled: false,
                     position: 1,
                   }, {
                     value: "Service Request",
                     choice_enabled: true,
                     position: 2,
                   }, {
                     value: "Major Incident",
                     choice_enabled: true,
                     position: 3,
                   }]
        ticket_field = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
        put :update, params: { jsonData: @default_fields.push({
                                                                field_type: "default_ticket_type",
                                                                id: ticket_field.id,
                                                                label_in_portal: "Type",
                                                                description: "Ticket type",
                                                                position: ticket_field.position,
                                                                state: ticket_field.state,
                                                                required: ticket_field.required,
                                                                required_for_closure: ticket_field.required_for_closure,
                                                                visible_in_portal: ticket_field.visible_in_portal,
                                                                editable_in_portal: ticket_field.editable_in_portal,
                                                                required_in_portal: ticket_field.required_in_portal,
                                                                choices: pv_attr,
                                                                levels: nil,
                                                                field_options: {},
                                                                visible_in_approvals_page: false,
                                                                default_field_choice: {},
                                                                workspace_id: @primary_ws.display_id,
                                                                type: "dropdown",
                                                                display_to_requesters: false,
                                                                action: "edit",
                                                                picklist_values_attributes: pv_attr
                                                              }

        ).to_json, workspace_id: @primary_ws.display_id }
        expect(flash["error"]).to include(" Type : #{I18n.t('flash.custom_fields.failure.major_incident_validation')} ")
      ensure
        @account.features.major_incident.destroy
      end

      it "should enable major incident option in form fields when incident enabled  - ESM enabled" do

        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
        incident_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Incident' }
        service_request_type = @account.ticket_types_from_cache.detect { |tt| tt.value == 'Service Request' }
        ticket_type_field = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
        args = {
          mod_type: 'ticket_field', enabled_choices: [incident_type.display_id, service_request_type.display_id], field_id: ticket_type_field.id,
          picklist_ids: [incident_type.display_id, service_request_type.display_id]
        }
        worker_instance = UpdateFieldChoiceMapping.new
        worker_instance.perform(args)
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
        pv_attr = [{
                     value: "Incident",
                     choice_enabled: true,
                     position: 1,
                   }, {
                     value: "Service Request",
                     choice_enabled: true,
                     position: 2,
                   }, {
                     value: "Major Incident",
                     choice_enabled: true,
                     position: 3,
                   }]
        put :update, params: { jsonData: @default_fields.push({
                                                                field_type: "default_ticket_type",
                                                                id: ticket_type_field.id,
                                                                label_in_portal: "Type",
                                                                description: "Ticket type",
                                                                position: ticket_type_field.position,
                                                                state: ticket_type_field.state,
                                                                required: ticket_type_field.required,
                                                                required_for_closure: ticket_type_field.required_for_closure,
                                                                visible_in_portal: ticket_type_field.visible_in_portal,
                                                                editable_in_portal: ticket_type_field.editable_in_portal,
                                                                required_in_portal: ticket_type_field.required_in_portal,
                                                                choices: pv_attr,
                                                                levels: nil,
                                                                field_options: {},
                                                                visible_in_approvals_page: false,
                                                                default_field_choice: {},
                                                                workspace_id: @primary_ws.display_id,
                                                                type: "dropdown",
                                                                display_to_requesters: false,
                                                                action: "edit",
                                                                picklist_values_attributes: pv_attr
                                                              }

        ).to_json, workspace_id: @primary_ws.display_id }
        ticket_type_field.picklist_values.reload
        expect(ticket_type_field.picklist_values.detect { |tt| tt.value.eql?(TicketConstants::MAJOR_INCIDENT) }.present?).to eq(true)
      ensure
        @account.features.major_incident.destroy
      end

      it "type should be visible when major incident feature enabled for non-esm" do
        request.env['HTTP_ACCEPT'] = 'application/json'
        Sidekiq::Testing.inline! do
          allow_any_instance_of(Subscription).to receive(:active?).and_return(true)
          @account.features.major_incident.create
        end
        get 'index', format: 'html'
        response.body.should =~ /type_visible\s*=\s*true/
      ensure
        @account.features.major_incident.destroy
      end

      it 'should create custom object lookup field for global workspace' do
        begin
          allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
          @account.enable_ticket_custom_lookup!
          label_name = Faker::Lorem.characters(number: 10)
          put :update, params: { jsonData: @default_fields.push({type:"lookup",
                                                       field_type: "custom_lookup",
                                                       label: label_name,
                                                       label_in_portal: label_name,
                                                       description: "",
                                                       required: false,
                                                       required_for_closure: false,
                                                       visible_in_portal: true,
                                                       editable_in_portal: true,
                                                       required_in_portal: false,
                                                       id: nil,
                                                       field_options: {data_source: "bo_#{Faker::Number.digit}", conditions: []},
                                                       choices: [],
                                                       levels: [],
                                                       action: "create"}).to_json }
          field = @account.ticket_fields.reload.detect { |f| f.label == label_name }
          expect(field).not_to be nil
        ensure
          @account.clear_ticket_custom_lookup!
        end
      end

      it 'should create standard object lookup field for global workspace' do
        begin

          allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
          @account.enable_ticket_custom_lookup!
          label_name = Faker::Lorem.characters(number: 10)
          put :update, params: { jsonData: @default_fields.push({type:"lookup",
                                                       field_type: "custom_lookup",
                                                       label: label_name,
                                                       label_in_portal: label_name,
                                                       description: "",
                                                       required: false,
                                                       required_for_closure: false,
                                                       visible_in_portal: true,
                                                       editable_in_portal: true,
                                                       required_in_portal: false,
                                                       id: nil,
                                                       field_options: {data_source: '1', conditions: []},
                                                       choices: [],
                                                       levels: [],
                                                       action: "create"}).to_json }
          field = @account.ticket_fields.reload.detect { |f| f.label == label_name }
          field.field_type.should be_eql("custom_lookup")
        ensure
          @account.clear_ticket_custom_lookup!
        end
      end
    end
  end

  describe "business_sr_type_names in ticket constants" do
    it 'should return SR types' do
      response = TicketConstants.business_sr_type_names
      expect(response).to eq TicketConstants::SR_TYPES_BY_NAME.reject { |a| a if a.include?('Service Request') }
    end
  end

  describe "It should nullify the tickets custom field column for a delete workspace field" do
    before_all do
      Account.fetch_by_id(@account.id).make_current
      @account = Account.current
      @dep_cust_field = create_dependent_custom_field(%w(test_custom_country test_custom_state test_custom_city))

      @account.ticket_fields.all_custom_fields.destroy_all
      @global_ws = Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global])
      @primary_ws = Workspace.primary_workspace
      @it_ws = create_workspaces()
      @primary_ws.make_current
      @account.ticket_fields.custom_fields.destroy_all
    end

    it 'should nullify ticket custom fields value - local ws lookup field (additional_data)' do

      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      @account.ticket_fields.all_custom_fields.destroy_all
      cws_lookup_field = create_lookup_field(Workspace.current.display_id)
      it_lookup_field = create_lookup_field(@it_ws.display_id)
      create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
      create_ticket_field_mapping(@account.id, { workspace_id: @it_ws.display_id })
      tkt1 = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id, custom_field: {  "#{cws_lookup_field.name}" => User.all.last.id} })
      tkt2 = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: @it_ws.display_id, custom_field: {  "#{it_lookup_field.name}" => User.all.last.id} })
      field_col_name1 = cws_lookup_field.reload.prefered_ff_col
      it_ws_field_col_name = it_lookup_field.reload.prefered_ff_col
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Ticket::UpdateTicketFieldValuesSidekiq, {custom_field_ids: [cws_lookup_field.id], workspace_id: cws_lookup_field.workspace_id})
      end
      expect(tkt1.reload.additional_data.safe_send(field_col_name1)).to be_nil
      expect(tkt2.reload.additional_data.safe_send(it_ws_field_col_name)).not_to be_nil
    end

    it 'should nullify ticket custom fields value - global lookup field (additional_data)' do

      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      gl_lookup_field = create_lookup_field(@global_ws.display_id)
      [Workspace.current, @it_ws].each do |workspace|
        create_ticket_field_mapping(@account.id, { workspace_id: workspace.display_id })
        workspace.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: workspace.display_id)
      end
      tkt1 = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id, custom_field: {  "#{gl_lookup_field.name}" => User.all.last.id} })
      tkt2 = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: @it_ws.display_id, custom_field: {  "#{gl_lookup_field.name}" => User.all.last.id} })
      field_col_name = gl_lookup_field.reload.prefered_ff_col
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Ticket::UpdateTicketFieldValuesSidekiq, {custom_field_ids: [gl_lookup_field.id], workspace_id: gl_lookup_field.workspace_id})
      end
      expect(tkt1.reload.additional_data.safe_send(field_col_name)).to be_nil
      expect(tkt2.reload.additional_data.safe_send(field_col_name)).to be_nil
    end

    it 'should nullify ticket custom fields value - multiselect drop (helpdesk_ticket_ms_values)' do

      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      cws_ms_field = create_multiselect_dropdown_field(['India', 'Australia', 'England', 'New Zealand'], Workspace.current.display_id)
      it_ms_field = create_multiselect_dropdown_field(['India', 'Australia', 'England', 'New Zealand'], @it_ws.display_id)
      [Workspace.current, @it_ws].each do |workspace|
        create_ticket_field_mapping(@account.id, { workspace_id: workspace.display_id })
        workspace.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: workspace.display_id)
      end
      tkt1 = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id, custom_field: {  "#{cws_ms_field.name}" => cws_ms_field.picklist_values.pluck(:display_id)} })
      tkt2 = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: @it_ws.display_id, custom_field: {  "#{it_ms_field.name}" => it_ms_field.picklist_values.pluck(:display_id)} })
      field_col_name1 = cws_ms_field.reload.prefered_ff_col
      it_ws_field_col_name = it_ms_field.reload.prefered_ff_col
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Ticket::UpdateTicketFieldValuesSidekiq, {custom_field_ids: [cws_ms_field.id], workspace_id: cws_ms_field.workspace_id})
      end
      expect(tkt1.reload.multi_select_values.multi_dropdown_data[field_col_name1]).to be_nil
      expect(tkt2.reload.multi_select_values.multi_dropdown_data[it_ws_field_col_name]).not_to be_nil
    end

    it 'should nullify ticket custom fields value - custom text field' do
      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      current_workspace = Workspace.current
      custom_field1 = create_custom_field('custom_text_field1', 'text', {workspace_id: current_workspace.display_id })
      custom_field1.save
      create_ticket_field_mapping(@account.id, { workspace_id: current_workspace.display_id })
      current_workspace.ticket_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: current_workspace.display_id)
      create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: current_workspace.display_id, custom_field: {  "#{custom_field1.name}": Faker::Lorem.characters(number: 10)} })
      expect_any_instance_of(BulkProcessing::UpdateAllInBatchesAsync).to receive(:execute).at_least(:once)
      allow_any_instance_of(BulkProcessing::UpdateAllInBatchesAsync).to receive(:push_to_downstream).and_return(true)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(Ticket::UpdateTicketFieldValuesSidekiq, {custom_field_ids: [custom_field1.id], workspace_id: custom_field1.workspace_id})
      end
    end

    it 'should verify global date only field - custom date_only (additional_data)' do

      allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(@account.ticket_types_from_cache)
      allow_any_instance_of(Workspace).to receive(:priority_matrix_values_from_cache).and_return(Account.current.priority_matrix_values_from_cache)
      allow_any_instance_of(Workspace).to(receive(:ticket_date_fields_column_to_config_from_cache).and_return({"gf_date_01" => true}))
      allow_any_instance_of(Helpdesk::Ticket).to receive(:conditions_priority_matrix).and_return(false)
      global_date_field = create_global_date_only_field
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      [Workspace.current, @it_ws, @global_ws].each do |workspace|
        create_ticket_field_mapping(@account.id, { workspace_id: workspace.display_id })
        workspace.ticket_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Helpdesk::TicketField", workspace_id: workspace.display_id)
      end
      date = Time.zone.now.strftime('%Y-%m-%d')
      tkt1 = create_ticket({status: Ticket::TicketField::TicketStatus::OPEN, workspace_id: Workspace.current.display_id, custom_field: {  "#{global_date_field.name}" => date} })
      field_col_name1 = global_date_field.reload.prefered_col_name
      expect(tkt1.reload.ticket_additional_data.safe_send(field_col_name1).in_time_zone('UTC'.freeze).beginning_of_day.to_s).to eq date.in_time_zone('UTC'.freeze).beginning_of_day.to_s
    end
  end

  describe '#save_onboarding_progress' do
    before(:each) do
      Config.destroy_nuo_progress!
      Config.clear_cache_for(:nuo_progress)
    end

    context 'when can_save_progress? returns false' do
      it 'should not save onboarding guide progress' do
        allow(controller).to receive(:can_save_progress?).and_return(false)
        label = "new_tf_#{Faker::Name.name.parameterize('_')}"
        put :update, params: { jsonData: @default_fields.push({ type: 'text',
            field_type: 'custom_text', label: label, label_in_portal: label, description: '',
            required: false, required_for_closure: false, visible_in_portal: true, editable_in_portal: true, required_in_portal: false, visible_in_approvals_page: true,
            id: nil, action: 'create'
        }).to_json }
        text_field = @account.ticket_fields.find_by(label: label)
        expect(text_field.label).to eq(label)
        expect(Config.nuo_progress).to be_nil
      end
    end
     context 'when can_save_progress? returns true' do
      it 'should save onboarding guide progress' do
        allow(controller).to receive(:can_save_progress?).and_return(true)
        label = "new_tf_#{Faker::Name.name.parameterize('_')}"
        put :update, params: { jsonData: @default_fields.push({ type: 'text',
            field_type: 'custom_text', label: label, label_in_portal: label, description: '',
            required: false, required_for_closure: false, visible_in_portal: true, editable_in_portal: true, required_in_portal: false, visible_in_approvals_page: true,
            id: nil, action: 'create'
        }).to_json }
        text_field = @account.ticket_fields.find_by(label: label)
        expect(text_field.label).to eq(label)
        expect(Config.nuo_progress[:config]['recommended_features']['helpdesk_management']).to include({'create_custom_fields' => true})
      end
     end

    context 'when account is in MSP mode', account_type: :msp do
      let(:label) { Faker::Name.name.parameterize('_') }

      context 'when can_save_progress? returns false' do
        before do
          allow(controller).to receive(:can_save_progress?).and_return(false)
        end

        it 'should not save onboarding guide progress' do
          put :update, params: { jsonData: @default_fields.push({ type: 'text',
                                                                  field_type: 'custom_text', label: label, label_in_portal: label, description: '',
                                                                  required: false, required_for_closure: false, visible_in_portal: true, editable_in_portal: true, required_in_portal: false, visible_in_approvals_page: true,
                                                                  id: nil, action: 'create'
                                                                }).to_json }
          text_field = @account.ticket_fields.find_by(label: label)
          expect(text_field.label).to eq(label)
          expect(Config.nuo_progress).to be_nil
        end
      end
      context 'when can_save_progress? returns true' do
        it 'should save onboarding guide progress' do
          put :update, params: { jsonData: @default_fields.push({ type: 'text',
                                                                  field_type: 'custom_text', label: label, label_in_portal: label, description: '',
                                                                  required: false, required_for_closure: false, visible_in_portal: true, editable_in_portal: true, required_in_portal: false, visible_in_approvals_page: true,
                                                                  id: nil, action: 'create'
                                                                }).to_json }
          text_field = @account.ticket_fields.find_by(label: label)
          expect(text_field.label).to eq(label)
          expect(Config.nuo_progress[:config]['recommended_features']['helpdesk_management']).to include({'create_custom_fields' => true})
        end
      end
    end
  end

  describe '#ticket field custom drop down cache with cache_ticket_picklists' do
    before_all do
      @primary_ws = Workspace.find_by(display_id: Workspace.primary_workspace_display_id)
      @primary_ws.make_current
      @ticket_drop_field = create_multiselect_dropdown_field([Faker::Lorem.word, Faker::Lorem.word, Faker::Lorem.word])
      @test_ticket = create_ticket(priority: 4, urgency: 1, status: 4, priority: 3, urgency: 1, responder_id: @agent.id, workspace_id: @primary_ws.display_id)
    end

    it 'should fetch custom drop down values from db without cache_ticket_picklists flag' do
      @account.clear_cache_ticket_picklists!
      @account.clear_picklists_cache
      drop_down_values = [Faker::Lorem.word, Faker::Lorem.word, Faker::Lorem.word]
      custom_drop_down_field = create_custom_field_dropdown(Faker::Lorem.word, drop_down_values, nil, @primary_ws.display_id)
      custom_drop_down_field.save
      @test_ticket.custom_field = {custom_drop_down_field.name => drop_down_values[0]}
      @test_ticket.save
      es_hash = JSON.parse(@test_ticket.to_esv2_json)
      expect(es_hash['custom_dropdown_values'].any? { |val| val.include?(drop_down_values[0]) })
    end

    it 'should fetch custom drop down values from cache with cache_ticket_picklists flag enabled' do
      @account.enable_cache_ticket_picklists!
      @account.clear_picklists_cache
      drop_down_values = [Faker::Lorem.word, Faker::Lorem.word, Faker::Lorem.word]
      custom_drop_down_field = create_custom_field_dropdown(Faker::Lorem.word, drop_down_values, nil, @primary_ws.display_id)
      custom_drop_down_field.save
      @test_ticket.custom_field = {custom_drop_down_field.name => drop_down_values[1]}
      @test_ticket.save
      es_hash = JSON.parse(@test_ticket.to_esv2_json)
      expect(Account.current.ticket_picklist_data_from_cache.fetch(cached_picklist_key(custom_drop_down_field.id), [])).to_not be_nil
      expect(es_hash['custom_dropdown_values'].any? { |val| val.include?(drop_down_values[1]) })
    end

    it "should render central heavy fields with custom drop down" do
      @account.enable_cache_ticket_picklists!
      @account.clear_picklists_cache
      drop_down_values = [Faker::Lorem.word, Faker::Lorem.word, Faker::Lorem.word]
      custom_drop_down_field = create_custom_field_dropdown(Faker::Lorem.word, drop_down_values, nil, @primary_ws.display_id)
      custom_drop_down_field.save
      @test_ticket.custom_field = {custom_drop_down_field.name => drop_down_values[1]}
      @test_ticket.save
      json = ::Ticket::TicketBlueprint.render_as_json(@test_ticket, view: :central_heavy_fields)
      custom_field_values = []
      json['custom_fields'].each { |field| custom_field_values << field['value'] }
      expect(custom_field_values.include?(drop_down_values[1])).should be_truthy
    end
  end

  it 'should throw error while creating a custom dependant field with duplicate dropdown field label' do
    begin
      labels = %w(Nationality Player)
      field_choices = [
        { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
          { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
          { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
        ] },
        { 'label' => 'England', 'position' => '0', 'nested_options' => [
          { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alec Stewart', 'position' => '0', 'nested_options' => []},
          { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
        ] }
      ]
      labels1 = ['Player']
      field_choices1 = [
        { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
        { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
        { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
      ]
      pv_attr = [{ 'value' => 'Jacques Kallis' },
                { 'value' => 'AB De Villiers' },
                { 'value' => 'Alan Donald' }
                ]
      put :update, params: { jsonData: @default_fields.push(fetch_default_value_for_field(
                                                    {field_type: 'nested_field',
                                                    label: labels[0],
                                                    label_in_portal: labels[0],
                                                    choices: field_choices,
                                                    picklist_values_attributes: nil,
                                                    levels: [{label: labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                                id: nil, position: 4, type: 'dropdown', action: 'create'}
                                                                ]}),
                                                  fetch_default_value_for_field(
                                                    {label: labels1[0],
                                                    label_in_portal: labels1[0],
                                                    choices: field_choices1,
                                                    picklist_values_attributes: pv_attr})).to_json }
      parent_label = @account.ticket_fields.find_by(label: labels[0])
      parent_label.should be_an_instance_of(Helpdesk::TicketField)
      parent_label.nested_ticket_fields.find_by(label: labels[1]).should be_an_instance_of(Helpdesk::NestedTicketField)
      parent_aus = parent_label.picklist_values.find_by(value: 'England')
      parent_aus.should be_an_instance_of(Helpdesk::PicklistValue)
      parent_aus.pickable_type.should eql 'Helpdesk::TicketField'
      parent_aus.sub_picklist_values.find_by(value: 'Alec Stewart').should be_an_instance_of(Helpdesk::PicklistValue)
      parent_aus.sub_picklist_values.find_by(value: 'Alec Stewart').pickable_type.should eql 'Helpdesk::PicklistValue'
      expect(flash['error']).to include(labels1[0] + ' : ' + I18n.t('common_activities.custom_field_error'))
    ensure
      parent_label.destroy
    end
  end

  it 'should throw error while creating a dropdown field with empty label_in_portal' do
    begin
      label = Faker::Lorem.characters(number: 10)
      field_choices = [
        { 'label' => 'Freshdesk', 'position' => '0', 'nested_options' => [] },
        { 'label' => 'Freshservice', 'position' => '0', 'nested_options' => [] },
        { 'label' => 'Freshchat', 'position' => '0', 'nested_options' => [] }
      ]
      pv_attr = [{'value' => 'Freshdesk'}, {'value' => 'Freshservice'}, {'value' => 'Freshchat'}]
      put :update, params: { jsonData: fix_fields_sequence(@default_fields.push({
                                                    type: 'dropdown',
                                                    field_type: 'custom_dropdown',
                                                    label: label,
                                                    label_in_portal: nil,
                                                    description: '',
                                                    required: false,
                                                    required_for_closure: false,
                                                    visible_in_portal: true,
                                                    editable_in_portal: true,
                                                    required_in_portal: false,
                                                    visible_in_approvals_page: true,
                                                    id: nil,
                                                    choices: field_choices,
                                                    picklist_values_attributes: pv_attr,
                                                    levels: nil,
                                                    action: 'create'
                                                  })).to_json }
      custom_field = @account.ticket_fields.find_by(label: label)
      custom_field.should be_an_instance_of(Helpdesk::TicketField)
      custom_field.picklist_values.size.should be_eql(3)
      pl_val = custom_field.picklist_values.find_by(value: 'Freshchat')
      pl_val.should be_an_instance_of(Helpdesk::PicklistValue)
      pl_val.pickable_type.should eql('Helpdesk::TicketField')
      custom_field.field_options.dig('meta', 'visible_in_approvals_page').should be_truthy
      @account.clear_ticket_fields_from_cache
      dropdown_cache = @account.custom_dropdown_fields_from_cache
      expect(dropdown_cache.detect { |field| field.name.eql?(custom_field.name) }).to be_present
    end
  end

  it 'should throw error while creating a dropdown field with duplicate dependant field name' do
    begin
      labels = %w(Nationality Player)
      field_choices = [
        { 'label' => 'South Africa', 'position' => '0', 'nested_options' => [
          { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
          { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
        ] },
        { 'label' => 'England', 'position' => '0', 'nested_options' => [
          { 'label' => 'Paul Collingwood', 'position' => '0', 'nested_options' => []},
          { 'label' => 'Alec Stewart', 'position' => '0', 'nested_options' => []},
          { 'label' => 'James Anderson', 'position' => '0', 'nested_options' => []}
        ] }
      ]
      labels1 = ['Player']
      field_choices1 = [
        { 'label' => 'Jacques Kallis', 'position' => '0', 'nested_options' => []},
        { 'label' => 'AB De Villiers', 'position' => '0', 'nested_options' => []},
        { 'label' => 'Alan Donald', 'position' => '0', 'nested_options' => []}
      ]
      pv_attr = [{'value' => 'Jacques Kallis'},
                {'value' => 'AB De Villiers'},
                {'value' => 'Alan Donald'}
                ]
      put :update, params: { jsonData: @default_fields.push(fetch_default_value_for_field(
                                                    {label: labels1[0],
                                                    label_in_portal: labels1[0],
                                                    choices: field_choices1,
                                                    picklist_values_attributes: pv_attr}),
                                                  fetch_default_value_for_field(
                                                    {field_type: 'nested_field',
                                                    label: labels[0],
                                                    label_in_portal: labels[0],
                                                    choices: field_choices,
                                                    picklist_values_attributes: nil,
                                                    levels: [{label: labels[1], label_in_portal: labels[1], description: '', level: 2,
                                                                id: nil, position: 4, type: 'dropdown', action: 'create'}
                                                                ]})).to_json }
      parent_label = @account.ticket_fields.find_by(label: labels1[0])
      parent_label.should be_an_instance_of(Helpdesk::TicketField)
      parent_label.picklist_values.size.should be_eql(3)
      pl_val = parent_label.picklist_values.find_by(value: 'AB De Villiers')
      pl_val.should be_an_instance_of(Helpdesk::PicklistValue)
      pl_val.pickable_type.should eql 'Helpdesk::TicketField'
      expect(flash['error']).to include(labels1[0] + ' : ' + I18n.t('common_activities.custom_field_error'))
    ensure
      parent_label.destroy
    end
  end

  it 'should throw error when updating a status field label with duplicate label' do
    allow_any_instance_of(Account).to receive(:ticket_field_custom_label?).and_return(true)
    begin
      custom_label = 'priority'
      @default_fields.detect { |field| field[:field_type] == 'default_status' }.merge!({ action: 'edit', type: 'dropdown', label: custom_label })
      put :update, params: { jsonData: @default_fields.to_json }
      expect(flash['error']).to include(custom_label + ' : ' + I18n.t('common_activities.custom_field_error'))
    end
  end

  it 'should throw error when updating a custom field label with duplicate label' do
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
                                      name: "custom_field_#{@account.id}",
                                      flexifield_def_entry_id: nil, prefered_ff_col: 'cpf_80')

    custom_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    @account.reload
    put :update, params: { jsonData: @default_fields.push({ field_type: 'custom_paragraph',
                                                    id: custom_field.id,
                                                    label: 'status',
                                                    action: 'edit' }).to_json }
    custom_field = @account.ticket_fields.find_by(name: 'custom_field_1')
    expect(custom_field).to be_an_instance_of(Helpdesk::TicketField)
    expect(flash['error']).to include('status : ' + I18n.t('common_activities.custom_field_error'))
  ensure
    custom_field.destroy!
  end

  it 'should succeed when updating a custom field label with unique label' do
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
                                      name: "custom_field_#{@account.id}",
                                      flexifield_def_entry_id: nil, prefered_ff_col: 'cpf_80')

    custom_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    @account.reload
    put :update, params: { jsonData: @default_fields.push({ field_type: 'custom_paragraph',
                                                    id: custom_field.id,
                                                    label: 'custom field edited',
                                                    action: 'edit' }).to_json }
    custom_field = @account.ticket_fields.find_by(name: 'custom_field_1')
    expect(custom_field).to be_an_instance_of(Helpdesk::TicketField)
    expect(flash['error']).to be_nil
  ensure
    custom_field.destroy!
  end

  it 'should succeed when updating a custom field property' do
    custom_field = FactoryBot.build( :ticket_field, account_id: @account.id,
                                      name: "custom_field_#{@account.id}",
                                      flexifield_def_entry_id: nil, prefered_ff_col: 'cpf_80')

    custom_field.save
    create_ticket_field_mapping(@account.id, { workspace_id: Workspace.current.display_id })
    @account.reload
    put :update, params: { jsonData: @default_fields.push({ field_type: 'custom_paragraph',
                                                    id: custom_field.id,
                                                    required: true,
                                                    action: 'edit' }).to_json }
    custom_field = @account.ticket_fields.find_by(name: 'custom_field_1')
    expect(custom_field).to be_an_instance_of(Helpdesk::TicketField)
    expect(flash['error']).to be_nil
  ensure
    custom_field.destroy!
  end

  private

  def cached_picklist_key(id)
    "#{id}_#{Helpdesk::TicketField.name}"
  end
end
