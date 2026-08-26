require_relative '../../spec_helper'

describe TicketFieldsController do
	include TicketHelper
  include Itil::AdminHelper
	include Ticket::TicketFieldsHelper
	include WorkspaceHelper

  setup :activate_authlogic

  let(:ticket_fields_data) { ticket_field_hash(@account.ticket_fields, @account)}

  let(:category_hash) do  {"action" => "create", "type" => "dropdown", "field_type" => "default_category", "name" => "category_#{Faker::Lorem.characters(number: 30)}", "label" => "Categories", "label_in_portal" => "Categories", "description" => "", "position" => 11, "active" => true, "required" => false, "required_for_closure" => false, "id" => nil, "visible_in_portal" => true, "editable_in_portal" => true, "required_in_portal" => true,
        "choices" => [
			{
			  'label' => 'category 1',
			  'position' => '0',
			  'nested_options' => [
				{
				  'label' => 'subcategory 1',
				  'position' => '0',
				  'nested_options' => [
					{ 'label' => 'item 1', 'position' => '0' },
					{ 'label' => 'item 2', 'position' => '0' }
				  ]
				},
				{
				  'label' => 'subcategory 2',
				  'position' => '0',
				  'nested_options' => [
					{ 'label' => 'item 1', 'position' => '0' },
					{ 'label' => 'item 2', 'position' => '0' }
				  ]
				},
				{
				  'label' => 'subcategory 3',
				  'position' => '0',
					'nested_options' => []
				}
			  ]
			},
			{
			  'label' => 'category 2',
			  'position' => '0',
			  'nested_options' => [
				{
				  'label' => 'subcategory 1',
				  'position' => '0',
				  'nested_options' => [
					{ 'label' => 'item 1', 'position' => '0' },
					{ 'label' => 'item 2', 'position' => '0' }
				  ]
				}
			  ]
			}
		  ],
        "levels" => [{"name" => "sub_category_#{Faker::Lorem.characters(number: 30)}", "label" => "Sub Categories" , "label_in_portal" => "Sub Categories", "description" => "", "level" => 2, "id" => nil, "position" => 1, "type" => "dropdown"}, {"name" => "item_category_#{Faker::Lorem.characters(number: 30)}", "label" => "Items" , "label_in_portal" => "Items", "description" => "", "level" => 3, "id" => nil, "position" => 1, "type" => "dropdown"}]} end

  before do
    @account.reload
		@account.make_current
    @agent.reload
    login_admin
  end

  	describe "default_category" do

	  	before do
				@account.reload
				@agent.reload
	    end

	  	it "create" do 
	      ticket_fields_data << category_hash
	      put :update, params: { :jsonData => ticket_fields_data.to_json }
              [:ticket, :change].each do |mod|
                @account.send("#{mod}_fields").category_field[:label].should be_eql("Categories")
              end
              [:problem, :release].each do |mod|
                @account.send("#{mod}_fields").category_field[:label].should be_eql("Category")
              end
	      @account.ticket_fields.category_field.required_in_portal.should be_eql(true)
	    end

	    it "update" do
				ticket_fields_data << category_hash
				put :update, params: { jsonData: ticket_fields_data.to_json }

	      label_in_portal = Faker::Lorem.characters(number: 30)
	      @account.ticket_fields.reload
				ticket_fields_data_new = ticket_field_hash(@account.ticket_fields, @account)
				ticket_fields_data_new.each do |f|
	        if f[:field_type] == "default_category" 
	          f[:label_in_portal] = label_in_portal
	          f[:required_in_portal] = false
	          f[:editable_in_portal] = false
	          f[:visible_in_portal] = false
	          f[:action] = "edit"
	        end
        end
	      put :update, params: { jsonData: ticket_fields_data_new.to_json }
	      @account.ticket_fields.category_field.label_in_portal.should be_eql(label_in_portal)
	      @account.ticket_fields.category_field.required_in_portal.should be_eql(false)
	      @account.ticket_fields.category_field.editable_in_portal.should be_eql(false)
	      @account.ticket_fields.category_field.visible_in_portal.should be_eql(false)
	    end

	end

	describe "dynamic_sections" do

    before do
			@account.reload
			@agent.reload
			labels = ['Freshmovies']
			# ffs_04 is created here
			flexifield_def_entry = FactoryBot.build(:flexifield_def_entry, flexifield_def_id: @account.flexi_field_defs.find_by(module: 'Ticket').id,
																							 flexifield_alias: "#{labels[0].downcase}_#{@account.id}",
																							 flexifield_name: 'ffs_04',
																							 flexifield_order: 5,
																							 flexifield_coltype: 'dropdown',
																							 account_id: @account.id
			)
			flexifield_def_entry.save

      parent_custom_field = FactoryBot.build(:ticket_field, account_id: @account.id,
																							name: "#{labels[0].downcase}_#{@account.id}",
																							label: labels[0],
																							label_in_portal: labels[0],
																							field_type: 'custom_dropdown',
																							description: '',
																							flexifield_def_entry_id: flexifield_def_entry.id)
      parent_custom_field.save
      @account.reload

			field_choices = [['Get Smart', '0'],
											 ['Pursuit of Happiness', '0'],
											 %w[Armaggedon 0]]

			picklist_vals_l1 = []
			field_choices.map(&:first).each_with_index do |l1_val, index1|
				picklist_vals_l1 << FactoryBot.build(:picklist_value, account_id: @account.id,
																							pickable_type: 'Helpdesk::TicketField',
																							pickable_id: parent_custom_field.id,
																							position: index1 + 1,
																							value: l1_val)
				picklist_vals_l1.last.save
			end
			create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace.display_id })
      @parent_ticket_field = @account.ticket_fields.find_by(label: labels[0])
      @pl_value_id = @parent_ticket_field.picklist_values.create(value: Faker::Lorem.characters(number: 6)).id
    end

		it "should create a new section with section fields" do  # done
		    put :update, params: { :jsonData => ticket_fields_data.push({:type => "paragraph",
		                                                    :field_type => "custom_paragraph",
		                                                    :label => "Section Field 1",
		                                                    :label_in_portal => "Section Field 1",
		                                                    :description => "",
		                                                    :active => true,
		                                                    :required => false,
		                                                    :required_for_closure => false,
		                                                    :visible_in_portal => true,
		                                                    :editable_in_portal => true,
		                                                    :required_in_portal => false,
		                                                    :id => nil,
		                                                    :field_options => {:section => true},
		                                                    :choices => [],
		                                                    :levels => [],
		                                                    :action => "create"}).to_json,
		                :jsonSectionData => [{
		                                        label: 'Section 1',
		                                        picklist_ids: [{ 'picklist_value_id' => @pl_value_id }],
		                                        action: 'save',
		                                        parent_field_id: @parent_ticket_field.id,
		                                        section_fields: [{
		                                            field_name: 'Section Field 1',
		                                            position: 1
		                                        }]
		                                    }].to_json }
		    new_field = @account.ticket_fields.find_by(label: "Section Field 1")
		    new_field.should be_an_instance_of(Helpdesk::TicketField)
		    @account.ticket_sections.find_by(label: "Section 1").should be_an_instance_of(Helpdesk::Section)
		    new_field.section_fields.find_by(base_field_id: new_field.id).should be_an_instance_of(Helpdesk::SectionField)
		end

    it 'should be able to edit/add custom fields to 6th section field along with MIM section field' do
      section_fields = []
      5.times do |i|
        section_fields << create_section_field({
          name: "section_field_#{i + 1}_#{Time.now.to_i}",
          field_type: :text,
          skip_delete_section_field: true
        })
      end

      section5 = section_fields.last
      pl_value_id = section5.picklist_values.first.id
      new_para_field_label = "custom_paragraph_field_#{Time.now.to_i}"
      new_para_field = create_custom_field_ticket(new_para_field_label , :paragraph)

      put :update, params: {
        jsonData: ticket_fields_data.push({
          id: new_para_field.id,
          type: 'paragraph',
          field_type: 'custom_paragraph',
          label: new_para_field_label,
          label_in_portal: new_para_field_label,
          description: '',
          active: true,
          required: false,
          required_for_closure: false,
          visible_in_portal: true,
          editable_in_portal: true,
          required_in_portal: false,
          field_options: {section: true},
          choices: [],
          levels: [],
          action: 'edit'
        }).to_json,
        jsonSectionData: [{
          id: section5.sections.first.id,
          label: 'Section 5',
          parent_field_id: section5.id,
          section_fields: [{
            position: 2,
            field_name: new_para_field_label,
            field_id: new_para_field.id
          }],
          picklist_ids: [{
            picklist_value_id: pl_value_id
          }],
          action: 'save'
        }].to_json
      }

      section5.reload
      expect(section5.sections.first.section_fields.count).to eq(2)
      expect(section5.sections.first.section_fields.last.base_field_id).to eq(new_para_field.id)
    end

		it "should move a section field from one section to another section, data version change verification after copy" do
			flexifield_def_id = @account.flexi_field_defs.find_by(name: "Ticket_#{@account.id}").id
			ff_def_entry = FactoryBot.build(:flexifield_def_entry, flexifield_def_id: flexifield_def_id,
				flexifield_alias: "section_field_21_#{@account.id}",
				flexifield_name: 'ff_text10', account_id: @account.id)
			ff_def_entry.save
			new_field = FactoryBot.build(:ticket_field, account_id: @account.id,
				name: "section_field_21_#{@account.id}",
				label: 'Section Field 21', label_in_portal: 'Section Field 21',
				field_options: { section: true }, flexifield_def_entry_id: ff_def_entry.id)
			new_field.save
			parent_ticket_field = @account.ticket_fields.find_by(label: 'Freshmovies')
			pl_value_id = parent_ticket_field.picklist_values.create(value: Faker::Lorem.characters(number: 6)).id
			new_pl_value_id = parent_ticket_field.picklist_values.create(value: Faker::Lorem.characters(number: 6)).id
			section = FactoryBot.build(:section, label: 'Section 3', field_id: parent_ticket_field.id, field_type: 1, account_id: @account.id)
			section.section_picklist_mappings.build(picklist_id: pl_value_id, picklist_type: 1)
			section.section_fields.build(base_field_id: new_field.id, base_field_type: Helpdesk::TicketField.name, position: 1)
			section.save
			section_field = section.section_fields.first
			previous_version = DataVersion::Account.get(@account.id)
			put :update, params: { jsonData: ticket_fields_data.to_json,
			jsonSectionData: [
				{
					id: section.id,
					label: 'Section 3',
					parent_field_id: parent_ticket_field.id,
					section_fields: [
						{
							id: section_field.id,
							position: 1,
							field_id: new_field.id,
							action: 'delete'
						}
					],
					picklist_ids: [{ picklist_value_id: pl_value_id }], action: 'save'
				},
				{
					label: 'Section 4',
					parent_field_id: parent_ticket_field.id,
					picklist_ids: [{ picklist_value_id: new_pl_value_id }], action: 'save',
					section_fields: [{ position: 1, field_id: new_field.id }]
				}
			].to_json }
			new_version = DataVersion::Account.get(@account.id)
			previous_version.should_not be_eql(new_version)
			new_section = @account.ticket_sections.find_by(label: 'Section 4')
			new_section.should be_an_instance_of(Helpdesk::Section)
			new_section.section_fields.first.base_field_id.should be_eql(new_field.id)
		end

		it "change section field position & delete existing section-picklist releationship" do 
			create_ticket_custom_fields([:dropdown])
		    parent_field = @account.ticket_fields_with_nested_fields.find_by(label: Itil::AdminHelper::CUSTOM_FIELDS[:dropdown][:label])
			create_ticket_custom_fields([:paragraph])
			new_field1 = @account.ticket_fields_with_nested_fields.find_by(label: Itil::AdminHelper::CUSTOM_FIELDS[:paragraph][:label])
			create_ticket_custom_fields([:checkbox])
			new_field2 = @account.ticket_fields_with_nested_fields.find_by(label: Itil::AdminHelper::CUSTOM_FIELDS[:checkbox][:label])
		    
		    pl_value_id_1 = parent_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id
		    pl_value_id_2= parent_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id

		    section = FactoryBot.build(:section, label: "Section 5", field_id: parent_field.id, field_type: 1, account_id: @account.id)
		    section.section_picklist_mappings.build(:picklist_id => pl_value_id_1, :picklist_type => 1)
		    section.section_fields.build(base_field_id: new_field1.id,
		                                 base_field_type: "Helpdesk::TicketField",
		                                 position: 1)
		    section.save
		    sec_field1 = section.section_fields.find_by(base_field_id: new_field1.id)
		    section.section_fields.build(base_field_id: new_field2.id,
		                                 base_field_type: "Helpdesk::TicketField",
		                                 position: 2)
		    section.save
		    sec_field2 = section.section_fields.find_by(base_field_id: new_field2.id)

        put :update, params: { jsonData: ticket_fields_data.push(
          {
            id: new_field1.id,
            type: 'paragraph',
            field_type: 'custom_paragraph',
            label: new_field1.label,
            description: '',
            active: true,
            required: false,
            required_for_closure: false,
            field_options: {section: true},
            choices: [],
            levels: [],
            action: 'edit'
          },
          {
            id: new_field2.id,
            type: 'paragraph',
            field_type: 'custom_paragraph',
            label: new_field2.label,
            description: '',
           active: true,
            required: false,
            required_for_closure: false,
            field_options: {section: true},
            choices: [],
            levels: [],
            action: 'edit'
          }
        ).to_json,
        jsonSectionData: [
          {
            id: section.id,
            label: 'Section 5',
            parent_field_id: parent_field.id,
            section_fields: [
              {
                id: sec_field1.id,
                position: 2,
                field_id: new_field1.id
              },
              {
                id: sec_field2.id,
                position: 1,
                field_id: new_field2.id
              }
            ],
            picklist_ids: [{ picklist_value_id: pl_value_id_2 }],
            action: 'save'
          }
        ].to_json }
		    new_section = @account.ticket_sections.find_by(label: "Section 5")
		    new_section.section_picklist_mappings.first.picklist_id.should be_eql(pl_value_id_2)
		    new_field1.section_fields.first.position.should be_eql(2)
		    new_field2.section_fields.first.position.should be_eql(1)
		end

		it "should restrict with section limit" do 
			labels = ['LimitCheck']
      # ffs_05 is created here
      flexifield_def_entry = FactoryBot.build(
        :flexifield_def_entry,
        flexifield_def_id: @account.flexi_field_defs.find_by(module: 'Ticket').id,
        flexifield_alias: "#{labels[0].downcase}_#{@account.id}",
        flexifield_name: 'ffs_05',
        flexifield_order: 5,
        flexifield_coltype: 'dropdown',
        account_id: @account.id
      )
      flexifield_def_entry.save

		    parent_ticket_field = FactoryBot.build(:ticket_field, account_id: @account.id,
		                                            :name => "#{labels[0].downcase}_#{@account.id}",
		                                            :label => labels[0],
		                                            :label_in_portal => labels[0],
		                                            :field_type => "custom_dropdown",
		                                            :field_options => {:section_present => true},
		                                            :description => "",
		                                            :flexifield_def_entry_id => flexifield_def_entry.id)
		    parent_ticket_field.save
		    @account.reload

		    field_choices = [["Get Smart","0"],
		                     ["Pursuit of Happiness","0"],
		                     ["Armaggedon","0"]
		                     ]

		    picklist_vals_l1 = []
		    field_choices.map(&:first).each_with_index do |l1_val, index1|
		      picklist_vals_l1 << FactoryBot.build(:picklist_value, account_id: @account.id,
		                                            :pickable_type => 'Helpdesk::TicketField',
		                                            :pickable_id => parent_ticket_field.id,
		                                            :position => index1+1,
		                                            :value => l1_val)
		      picklist_vals_l1.last.save
		    end
        create_ticket_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace.display_id })
		    pl_value_id = parent_ticket_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id
			ticket_fields_data_new = ticket_field_hash(@account.reload.ticket_fields, @account)
		    put :update, params: { jsonData: ticket_fields_data_new.push({type: 'paragraph',
		                                                    :field_type => "custom_paragraph",
		                                                    :label => "Section Field 3",
		                                                    :label_in_portal => "Section Field 3",
		                                                    :description => "",
		                                                    :active => true,
		                                                    :required => false,
		                                                    :required_for_closure => false,
		                                                    :visible_in_portal => true,
		                                                    :editable_in_portal => true,
		                                                    :required_in_portal => false,
		                                                    :id => nil,
		                                                    :field_options => {:section => true},
		                                                    :choices => [],
		                                                    :levels => [],
		                                                    :action => "create"}).to_json,
		                :jsonSectionData => [{
		                                        :label => "Section 6", 
		                                        :picklist_ids => [{ "picklist_value_id" => pl_value_id }], 
		                                        :action => "save", 
		                                        :parent_field_id => parent_ticket_field.id,
		                                        :section_fields => [{
		                                            :field_name => "Section Field 3", 
		                                            :position => 1
		                                        }]
		                                    }].to_json }
		    @account.ticket_sections.pluck(:field_id).include?(parent_ticket_field.id).should be_eql(true)
		end

	end

end
