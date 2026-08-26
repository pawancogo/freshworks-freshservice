shared_examples_for :CustomFieldActions do
	let(:random_custom_field_label) { SafeCustomFieldLabel.generate }
	let(:random_custom_field_label_alt) { SafeCustomFieldLabel.generate }

	let(:form_field) { fetch_itil_custom_fields(module_name) }
	let(:custom_field) { create_custom_field(module_name) }
	let(:nested_field) { create_custom_field(module_name,{:field_type => "nested_field"}) }
	let(:category_hash) do {"action" => "create", "type" => "dropdown", "field_type" => "default_category", "name" => "category", "label" => "Categories", "description" => "", "position" => 11, "active" => true, "required" => false, "required_for_closure" => false, "id" => nil,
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
						  'position' => '0'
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
				"levels" => [{"name" => "sub_category", "label" => "Sub Categories", "description" => "", "level" => 2, "id" => nil, "position" => 1, "type" => "dropdown"}, {"name" => "item_category", "label" => "Items", "description" => "", "level" => 3, "id" => nil, "position" => 1, "type" => "dropdown"}]}
			end
	let(:field_class) { {ticket: Helpdesk::TicketField, problem: Itil::ProblemField, change: Itil::ChangeField, release: Itil::ReleaseField} }
	let(:field_type) { {ticket: 1, problem: 2, change: 3, release: 4} }
	let(:fieldable_class) { {ticket: Helpdesk::TicketField, problem: Itil::CustomFormField, change: Itil::CustomFormField, release: Itil::CustomFormField} }

    before(:each) do
			login_admin
			@audit_ip = IPAddr.new(rand(2**32),Socket::AF_INET).to_s
			request.env['CLIENT_IP'] = @audit_ip
  	end

	describe "FETCH FORM FIELDS INDEX PAGE" do
		it "index" do
			get :index
			expect(response).to be_successful
			response.should render_template "itil/#{module_name}_fields/index"
		end
	end

	describe "CRUD OPERATIONS" do

	  after(:each) do
	  	if module_name.eql?('change')
			  Thread.current[:message_uuid] = Faker::Lorem.characters(number: 30)
			  job = FreshPipe.jobs.last
			  args = job['args'][0]['params'].deep_symbolize_keys!
			  freshpipe = FreshpipeServices::PushToCentral.new(nil)
			  freshpipe.build_payload(args)
			  res = freshpipe.jsonified_payload
			  expect(res).to match_audit_log_payload_v2
			end
	  end

		context "create" do

			it "create_field" do
				field_choices = [
					{ 'label' => 'First Choice', 'position' => '0'},
					{ 'label' => 'Second Choice', 'position' => '0'}
				]
				cf_count = @account.send("#{module_name}_fields").visible.count
				form_field << {"type" => "dropdown", "label" => random_custom_field_label, "description" => "", "field_type" => "custom_dropdown", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil,
					"choices" => field_choices, "levels" => [], "action" => "create", "picklist_values_attributes" => [{"value" => "First Choice", "position" => 1}, {"value" => "Second Choice", "position" => 2}]}
				put :update, params: { :jsonData => form_field.to_json }
				@account.send("#{module_name}_fields").visible.count.should be_eql(cf_count + 1)
			end

			it "Should throw error when we create duplicate field labels by skipping the controller validation" do
				field_choices = [
					{ 'label' => 'First Choice', 'position' => '0'},
					{ 'label' => 'Second Choice', 'position' => '0'}
				]
				field_label = form_field.first[:label]
				form_field << {"type": "dropdown", "label": field_label, "description": "", "field_type": "custom_dropdown", "active": true, "required": false, "required_for_closure": false, "id": nil,
					"choices": field_choices, "levels": [], "action": "create", "picklist_values_attributes": [{"value": "First Choice", "position": 1}, {"value": "Second Choice", "position": 2}]}
				put :update, params: { jsonData: form_field.to_json }
				allow_any_instance_of("#{field_class[module_name.to_sym]}sController".constantize).to receive(:validate_field_name_duplication).and_return(true)
				form_field << {"type": "dropdown", "label": field_label, "description": "", "field_type": "custom_dropdown", "active": true, "required": false, "required_for_closure": false, "id": nil,
					"choices": field_choices, "levels": [], "action": "create", "picklist_values_attributes": [{"value": "First Choice", "position": 1}, {"value": "Second Choice", "position": 2}]}
				put :update, params: { jsonData: form_field.to_json }
				expect(flash[:error]).to eql(" #{field_label} : #{I18n.t('common_activities.custom_field_error')} ")
				expect(response).not_to be_successful
			end

			it "create_nested_field" do
				# Parent and nested levels must use different labels or `field_name` collides and nested create rolls back the parent.
				l_name = random_custom_field_label
				l2_label = random_custom_field_label_alt
				l3_label = SafeCustomFieldLabel.generate
				cf_count = @account.send("#{module_name}_fields").visible.count
				form_field << {"type" => "dropdown", "label" => l_name, "description" => "", "field_type" => "nested_field", "active" => true, "required" => false, "required_for_closure" => false, "id" => nil,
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
						  'position' => '0'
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
					"levels" => [{"label" => l2_label, "description" => "", "level" => 2, "id" => nil, "position" => 1, "type" => "dropdown", "action" => "edit"}, {"label" => l3_label, "description" => "", "level" => 3, "id" => nil, "position" => 1, "type" => "dropdown", "action" => "create"}], "action" => "create"}
				put :update, params: { :jsonData => form_field.to_json }
				@account.send("#{module_name}_fields").visible.count.should be_eql(cf_count + 1)
				@account.send("#{module_name}_fields").find_by(label: l_name).nested_fields.count.should be_eql(2)
			end

			it "Should throw error when we create duplicate field labels for nested 2 level field" do
				nested_field
				l_name = random_custom_field_label
				field_label = form_field.first[:label]
				form_field << {"type": "dropdown", "label": l_name, "description":"", "field_type": "nested_field", "active": true, "required": false, "required_for_closure": false, "id": nil,
					"choices": [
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
							  'position' => '0'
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
						"levels": [{"label": field_label, "description": "", "level": 2, "id": nil, "position": 1, "type": "dropdown", "action": "edit"}, {"label": random_custom_field_label, "description": "", "level": 3, "id": nil, "position": 1, "type": "dropdown", "action": "create"}], "action": "create"}
				put :update, params: { jsonData: form_field.to_json }
				expect(flash[:error]).to eql(" #{field_label} : #{I18n.t('common_activities.custom_field_error')} ")
				expect(response).not_to be_successful
			end

		end

		context "update" do

			it "edit_field" do
				choices = []
				pl_count = custom_field.picklist_values.count
				pl_arr = custom_field.picklist_values.each_with_object([]) do |obj,arr|
					choices << [Faker::Lorem.characters(number: 30), obj.id]
					arr << {"value" => Faker::Lorem.characters(number: 30), "position" => obj.position, "id" => obj.id }
				end
				form_field << {"field_type" => "custom_dropdown", "id" => custom_field.id, "name" => custom_field.name, "label" => custom_field.label, "description" => "", "position" => custom_field.position, "active" => true, "required" => false, "required_for_closure" => false, "choices" => choices << %w[third_choice_check 0],
					"levels" => nil, "type" => "dropdown", "picklist_values_attributes" => pl_arr << {"value" => "third_choice_check", "position" => 3}, "action" => "edit"}
				put :update, params: { :jsonData => form_field.to_json }
				@account.send("#{module_name}_fields").visible.find(custom_field.id).picklist_values.count.should be_eql(pl_count + 1)
			end

			it "edit_nested_field" do
				nf_count = nested_field.reload.nested_fields.count
				new_label = random_custom_field_label
				form_field.each do |f|
					if f[:field_type] == "nested_field" && f[:name] == nested_field.name
						f[:label] = new_label
						f[:action] = "edit"
					end
				end
				put :update, params: { :jsonData => form_field.to_json }
				@account.send("#{module_name}_fields").visible.find(nested_field.id).label.should be_eql(new_label)
			end

		end

		context "delete" do

			it "delete_field" do
				l_name = custom_field.label
				form_field.each do |f|
					f[:action] = "delete" if f[:label] == l_name
				end
				put :update, params: { :jsonData => form_field.to_json }
				@account.send("#{module_name}_fields").find_by(label: l_name).deleted.should be_eql(true)
			end

			it "delete_nested_field" do
				l_name = nested_field.label
				nf = nested_field.reload.nested_fields
				form_field.each do |f|
					if f[:label] == l_name 
						f[:choices] = [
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
								  'position' => '0'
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
						]
						f[:levels] = [{"label" => "second", "description" => "", "level" => 2, "id" => nf.first.id, "position" => 1, "type" => "dropdown", "action" => "edit"}, {"label" => "", "description" => "", "level" => 3, "id" => nf.second.id, "position" => 1, "type" => "dropdown", "action" => "delete"}]
						f[:action] = "delete"
					end
				end
			  put :update, params: { :jsonData => form_field.to_json }
				@account.send("#{module_name}_fields").find_by(label: l_name).nested_fields.last.deleted.should be_eql(true)
			end

		end

	end

	describe "default_category" do

		after(:each) do
	  	if module_name.eql?('change')
			  Thread.current[:message_uuid] = Faker::Lorem.characters(number: 30)
			  job = FreshPipe.jobs.last
			  args = job['args'][0]['params'].deep_symbolize_keys!
			  freshpipe = FreshpipeServices::PushToCentral.new(nil)
			  freshpipe.build_payload(args)
			  res = freshpipe.jsonified_payload
			  expect(res).to match_audit_log_payload_v2
			end
	  end

		it "update" do
			description = Faker::Lorem.characters(number: 30)
			form_field.each do |f|
				if f[:field_type] == "default_category" 
					f[:description] = description
					f[:action] = "edit"
				end
			end
			put :update, params: { :jsonData => form_field.to_json }
			@account.send("#{module_name}_fields").category_field.description.should be_eql(description)
		end

	end

	#once enabling dynamic sections for itil_modules, comments should be removed
	# describe "dynamic_sections" do 

	# 	 it "should create a new section with section fields" do  # done
	# 	    parent_field = create_custom_field(module_name)
	# 	    pl_value_id = parent_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id
	# 	    put :update, :jsonData => form_field.push({:type => "paragraph",
	# 	                                                    :field_type => "custom_paragraph",
	# 	                                                    :label => "Section Field 1",
	# 	                                                    :description => "",
	# 	                                                    :active => true,
	# 	                                                    :required => false,
	# 	                                                    :required_for_closure => false,
	# 	                                                    :id => nil,
	# 	                                                    :field_options => {:section => true},
	# 	                                                    :choices => [],
	# 	                                                    :levels => [],
	# 	                                                    :action => "create"}).to_json,
	# 	                :jsonSectionData => [{
	# 	                                        :label => "Section 1", 
	# 	                                        :picklist_ids => [{ "picklist_value_id" => pl_value_id }], 
	# 	                                        :action => "save", 
	# 	                                        :parent_field_id => parent_field.id,
	# 	                                        :section_fields => [{
	# 	                                            :field_name => "Section Field 1", 
	# 	                                            # :parent_field_id => parent_field.id, 
	# 	                                            :position => 1
	# 	                                        }]
	# 	                                    }].to_json
	# 	    new_field = @account.send("#{module_name}_fields").find_by_label("Section Field 1")
	# 	    new_field.should be_an_instance_of(field_class[module_name.to_sym])
	# 	    @account.send("#{module_name}_sections").find_by_label("Section 1").should be_an_instance_of(Helpdesk::Section)
	# 	    #new_field.section_fields assoc has to be enabled for itil modules
	# 	    new_field.section_fields.find_by_base_field_id(new_field.id).should be_an_instance_of(Helpdesk::SectionField)
	# 	  end

	# 	  it "should delete a section along with its section fields" do    #done
	# 	    new_field = create_custom_field(module_name, {:field_type => "custom_paragraph"})
	# 	    parent_field = create_custom_field(module_name)
	# 	    pl_value_id = parent_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id

	# 	    section = FactoryBot.build(:section, :label => "Section 2", :field_id =>parent_field.id, :field_type => field_type[module_name.to_sym], :account_id => @account.id)
	# 	    section.section_picklist_mappings.build(:picklist_id => pl_value_id, :picklist_type => 2)
	# 	    section.section_fields.build(:base_field_id => new_field.id,
	# 	                                 :base_field_type => fieldable_class[module_name.to_sym].to_s, 
	# 	                                 :position => 1)
	# 	    section.save
	# 	    sec_field = section.section_fields.find_by_base_field_id(new_field.id)
	# 	    put :update, :jsonData => form_field.push({:id => new_field.id,
	# 	                                                    :type => "paragraph",
	# 	                                                    :field_type => "custom_paragraph",
	# 	                                                    :label => new_field.label,
	# 	                                                    :description => "",
	# 	                                                    :active => true,
	# 	                                                    :required => false,
	# 	                                                    :required_for_closure => false,
	# 	                                                    :field_options => {:section => true},
	# 	                                                    :choices => [],
	# 	                                                    :levels => [],
	# 	                                                    :action => "delete"}).to_json,
	# 	                :jsonSectionData => [{
	# 	                                        :id => section.id,
	# 	                                        :label => "Section 2", 
	# 	                                        :section_fields => [{:id =>sec_field.id, 
	# 	                                        					 :field_id => new_field.id}], 
	# 	                                        :picklist_ids => [{ "picklist_value_id" => pl_value_id }], 
	# 	                                        :action => "delete"
	# 	                                    }].to_json
	# 	    @account.send("#{module_name}_fields").find_by_label("Section Field 2").should be_nil
	# 	    @account.send("#{module_name}_sections").find_by_label("Section 2").should be_nil
	# 	    #new_field.section_fields assoc has to be enabled for itil modules
	# 	    new_field.section_fields.find_by_base_field_id(new_field.id).should be_nil
	# 	  end

	# 	  it "should move a section field from one section to another section" do
	# 	    new_field = create_custom_field(module_name, {:field_type => "custom_paragraph"})
	# 	    parent_field = create_custom_field(module_name)
	# 	    pl_value_id = parent_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id
	# 	    new_pl_value_id = parent_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id
	# 	    section = FactoryBot.build(:section, :label => "Section 3", :field_id => parent_field.id, :field_type => field_type[module_name.to_sym], :account_id => @account.id)
	# 	    section.section_picklist_mappings.build(:picklist_id => pl_value_id, :picklist_type => 2)
	# 	    section.section_fields.build(:base_field_id => new_field.id,
	# 	                                 :base_field_type => fieldable_class[module_name.to_sym].to_s,
	# 	                                 :position => 1)
	# 	    section.save
	# 	    section_field = section.section_fields.first
	# 	    section_pl_mapping = section.section_picklist_mappings.first

	# 	    put :update, :jsonData => form_field.push({:id => new_field.id,
	# 	                                                    :type => "paragraph",
	# 	                                                    :field_type => "custom_paragraph",
	# 	                                                    :label => "Section Field 2",
	# 	                                                    :description => "",
	# 	                                                    :active => true,
	# 	                                                    :required => false,
	# 	                                                    :required_for_closure => false,
	# 	                                                    :field_options => {:section => true},
	# 	                                                    :choices => [],
	# 	                                                    :levels => [],
	# 	                                                    :action => "edit"}).to_json,
	# 	                :jsonSectionData => [{:id => section.id, 
	# 	                                      :label => "Section 3", 
	# 	                                      :parent_field_id => parent_field.id,
	# 	                                      :section_fields => [{
	# 	                                        :id => section_field.id, 
	# 	                                        :position => 1, 
	# 	                                        :field_id => new_field.id, 
	# 	                                        :action => "delete"}], 
	# 	                                      :picklist_ids => [{
	# 	                                        :picklist_value_id => pl_value_id}], 
	# 	                                      :action => "save"
	# 	                                        }, 

	# 	                                      {
	# 	                                        :label => "Section 4", 
	# 	                                        :parent_field_id => parent_field.id,
	# 	                                        :picklist_ids => [{
	# 	                                          :picklist_value_id => new_pl_value_id }], 
	# 	                                        :action => "save", 
	# 	                                        :section_fields => [{
	# 	                                          :position => 1,
	# 	                                          :field_id => new_field.id }]
	# 	                                      }].to_json
	# 	    new_section = @account.send("#{module_name}_sections").find_by_label("Section 4")
	# 	    new_section.should be_an_instance_of(Helpdesk::Section)
	# 	    new_section.section_fields.first.base_field_id.should be_eql(new_field.id)
	# 	  end

	# 	  it "change section field position & delete existing section-picklist releationship" do 
	# 	  	new_field_1 = create_custom_field(module_name, {:field_type => "custom_paragraph"})
	# 	  	new_field_2 = create_custom_field(module_name, {:field_type => "custom_paragraph"})
	# 	    parent_field = create_custom_field(module_name)
	# 	    pl_value_id_1 = parent_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id
	# 	    pl_value_id_2= parent_field.picklist_values.create(:value => Faker::Lorem.characters(number: 6)).id

	# 	    section = FactoryBot.build(:section, :label => "Section 5", :field_id =>parent_field.id, :field_type => field_type[module_name.to_sym], :account_id => @account.id)
	# 	    section.section_picklist_mappings.build(:picklist_id => pl_value_id_1, :picklist_type => 2)
	# 	    section.section_fields.build(:base_field_id => new_field_1.id,
	# 	                                 :base_field_type => fieldable_class[module_name.to_sym].to_s, 
	# 	                                 :position => 1)
	# 	    section.save
	# 	    sec_field_1 = section.section_fields.find_by_base_field_id(new_field_1.id)
	# 	    section.section_fields.build(:base_field_id => new_field_2.id,
	# 	                                 :base_field_type => fieldable_class[module_name.to_sym].to_s, 
	# 	                                 :position => 2)
	# 	    section.save
	# 	    sec_field_2 = section.section_fields.find_by_base_field_id(new_field_2.id)

	# 	    put :update, :jsonData => form_field.push({:id => new_field_1.id,
	# 	                                                    :type => "paragraph",
	# 	                                                    :field_type => "custom_paragraph",
	# 	                                                    :label => new_field_1.label,
	# 	                                                    :description => "",
	# 	                                                    :active => true,
	# 	                                                    :required => false,
	# 	                                                    :required_for_closure => false,
	# 	                                                    :field_options => {:section => true},
	# 	                                                    :choices => [],
	# 	                                                    :levels => [],
	# 	                                                    :action => "edit"},
	# 	                                                {:id => new_field_2.id,
	# 	                                                    :type => "paragraph",
	# 	                                                    :field_type => "custom_paragraph",
	# 	                                                    :label => new_field_2.label,
	# 	                                                    :description => "",
	# 	                                                    :active => true,
	# 	                                                    :required => false,
	# 	                                                    :required_for_closure => false,
	# 	                                                    :field_options => {:section => true},
	# 	                                                    :choices => [],
	# 	                                                    :levels => [],
	# 	                                                    :action => "edit"}).to_json,
	# 	                :jsonSectionData => [{
	# 	                                        :id => section.id,
	# 	                                        :label => "Section 5", 
	# 	                                        :parent_field_id => parent_field.id,
	# 	                                        :section_fields => [{
	# 	                                        :id => sec_field_1.id, 
	# 	                                        :position => 2, 
	# 	                                        :field_id => new_field_1.id},
	# 	                                        {
	# 	                                        :id => sec_field_2.id, 
	# 	                                        :position => 1, 
	# 	                                        :field_id => new_field_2.id}], 
	# 	                                        :picklist_ids => [{ "picklist_value_id" => pl_value_id_2 }], 
	# 	                                        :action => "save"
	# 	                                    }].to_json
	# 	    new_section = @account.send("#{module_name}_sections").find_by_label("Section 5")
	# 	    new_section.section_picklist_mappings.first.picklist_id.should be_eql(pl_value_id_2)
	# 	    #new_field.section_fields assoc has to be enabled for itil modules
	# 	    new_field_1.section_fields.first.position.should be_eql(2)
	# 	    new_field_2.section_fields.first.position.should be_eql(1)
	# 	  end

	# end

end
