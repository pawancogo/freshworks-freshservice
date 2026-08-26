# frozen_string_literal: true
require Rails.root.join('spec/spec_helper.rb')
require_relative Rails.root.join('spec/support/itil/change_helper.rb')
BLANK_VALUE = '...'
RSpec.describe Support::ChangesHelper, type: :helper do
  include ItilFieldsHelper
  include Itil::ChangeHelper
  include ApplicationHelper
  include SupportHelper
  include UsersHelper
  include DepartmentsTestHelper
  include WorkspaceHelper
  include described_class
  before { @agent.make_current }
  context 'change form element' do
    before_all do
      user = add_test_agent(Account.current)
      @user = user.make_current
      @portal = Account.current.portals.first
      now = (Time.now.to_f * 1000).to_i
      @params = { itil_change: portal_change_params(now) }
    end

    it 'should return rfc enabled fields' do
      change = create_change(workspace_id: 2)
      allow_any_instance_of(Support::ChangesHelper).to receive(:current_portal).and_return(@portal)
      fields = helper.rfc_enabled_fields(change.workspace)
      fields.each do |field|
        expect(field.field_options[:meta][:visible_in_portal]).to eq(true)
      end
    end
    it 'should not return fields that are not rfc enabled ' do
      field = create_custom_field('change', field_type: 'custom_checkbox')
      field.send(:write_attribute, :field_options, nil)
      change = create_change(workspace_id: 2)
      allow_any_instance_of(Support::ChangesHelper).to receive(:current_portal).and_return(@portal)
      allow(@portal).to receive(:change_fields_from_cache).and_return([field])
      fields = helper.rfc_enabled_fields(change.workspace)
      expect(fields).to eq([])
    end

    it 'should return item url if change instance varible is defined' do
      @change = create_change
      allow_any_instance_of(Support::ChangesHelper).to receive(:support_change_path).and_return("support/changes/#{@change.display_id}")
      expect(helper.item_url).to eq("support/changes/#{@change.display_id}")
    end

    it 'should return item url' do
      @item = create_change
      allow_any_instance_of(Support::ChangesHelper).to receive(:support_change_path).and_return("support/changes/#{@item.display_id}")
      expect(helper.item_url).to eq("support/changes/#{@item.display_id}")
    end

    it 'should set user' do
      @item = create_change(requester_id: User.current.id)
      helper.set_item_user
      expect(@item.requester_id).to eq(User.current.id)
    end

    it 'should set user if respond to account id is false' do
      @item = create_change(requester_id: User.current.id)
      allow(@item).to receive(:respond_to?).with('account_id=').and_return(false)
      helper.set_item_user
      expect(@item.requester_id).to eq(User.current.id)
    end

    it 'should return post persist with flash message if redirect to if false' do
      @change = create_change
      params = @params
      params[:action] = 'create'
      params[:redirect_to] = false
      allow_any_instance_of(Support::ChangesHelper).to receive(:params).and_return(params)
      allow_any_instance_of(Support::ChangesHelper).to receive(:support_change_path).and_return("support/changes/#{@change.display_id}")
      allow_any_instance_of(Support::ChangesHelper).to receive(:redirect_to).and_return(:item_url)
      allow(controller).to receive(:controller_name).and_return('test')
      result = helper.post_persist
      expect(result).to eq(:item_url)
    end
    it 'should return post persist if redirect to is true ' do
      @item = create_change(requester_id: User.current.id)
      flash = {}
      params = {}
      params[:redirect_to] = true
      allow_any_instance_of(Support::ChangesHelper).to receive(:params).and_return(params)
      allow_any_instance_of(Support::ChangesHelper).to receive(:support_change_path).and_return("support/changes/#{@item.display_id}")

      allow_any_instance_of(Support::ChangesHelper).to receive(:redirect_to).and_return(:item_url)
      helper.post_persist
      expect(flash[:notice]).to eq(nil)
    end

    it 'filter_list' do
      allow_any_instance_of(Support::ChangesHelper).to receive(:filter_support_changes_path).and_return('/support/changes/filter')
      expected_result = { all_changes: 'All Changes', my_closed: 'Closed Changes' }
      expect(helper.filter_list).to include(expected_result[:all_changes])
      expect(helper.filter_list).to include(expected_result[:my_closed])
      # Can we check for other return values here?
    end

    describe 'change label' do
      before(:each) do
        @field = @account.change_fields_from_cache.find { |field| field.name == 'status' }
        create_custom_field_with_meta(@field)
      end

      it 'should return change label' do
        expect(helper.change_label(change, @field)).to include(@field.name)
      end

      it 'should return change label when change fields rename is true' do
        allow_any_instance_of(Account).to receive(:change_fields_rename?).and_return(true)
        allow(@field).to receive(:editable_label?).and_return(true)
        expect(helper.change_label(change, @field)).to include(@field.name)
      end

      it 'should return change label when field name is nil' do
        allow(@field).to receive(:name).and_return(nil)
        expect(helper.change_label(change, @field)).to eq(nil)
      end
    end

    it '#build_item' do
      allow_any_instance_of(Support::ChangesHelper).to receive(:params).and_return(@params)
      allow(controller).to receive(:controller_name).and_return('test')
      item = build_item
      expect(item).to be_an_instance_of(Itil::Change)
    end

    it 'should return approval status' do
      approval_status = helper.get_approval_status(0)
      approval_status_translation = helper.approval_status_translation(0)
      expect(approval_status).to eq('requested')
      expect(approval_status_translation).to eq('Requested')
    end

    it 'should get user profile' do
      change = create_change
      attachment = build_attachment(change)
      allow_any_instance_of(User).to receive(:avatar_url_with_expiry).and_return(attachment)
      user_profile = get_user_profile(@user.id)
      profile_url = user_profile['profile_url']
      expect(profile_url).to eq(attachment)
    end

    it 'should get user profile' do
      user_profile = get_user_profile(123)
      expected_profile_url = "#{asset_host_url}/assets/misc/profile_blank_thumb.gif"
      profile_url = user_profile['profile_url']
      expect(profile_url).to eq(expected_profile_url)
      expect(user_profile['name']).to eq('Deleted')
    end

    it 'should render change attachments' do
      change = create_change
      attachment = change.attachments.build(content: fixture_file_upload('/attachment.txt', 'text/plain', :binary),
                                            description: Faker::Lorem.characters(number: 10),
                                            account_id: @account.id) # here we're building one object so the name should be attachment not attachments, right? Sounds confusing.
      change.save
      result = change_attachments(change)
      expect(result).to include(attachment.content_file_name)
    end

    it 'should render change cloud attachments' do
      change = create_change
      build_attachment(change)
      change.save
      cloud_hash = { name: 'test1.jpg', attachment_url: 'https://drive.google.com/file/d/test1.jpg', provider: 'google_drive' }
      allow(change).to receive(:cloud_files).and_return(([cloud_hash]))
      allow_any_instance_of(Support::ChangesHelper).to receive(:cloud_file_item).and_return(cloud_hash)
      result = helper.change_attachments(change)
      expect(result).to include(cloud_hash[:name])
    end

    it 'should render_planning_fields with attachments' do
      change = create_change
      @planning_items = [{ id: 1000026351, label: 'Reason for Change', attachments: [build_attachment(change)], value: '<div> Exchange Server 3 has gone down due to a CPU spike. Rebooting doesn’t solve the problem. </div>' }]
      expect(self).to receive(:planning_fields_attachments).exactly(@planning_items.length).time
      render_planning_fields(Account.current.itil_changes.first)
    end

    it 'should render_planning_fields without attachments' do
      create_change
      @planning_items = [{ id: 1000026351, label: 'Reason for Change', value: '<div> Exchange Server 3 has gone down due to a CPU spike. Rebooting doesn’t solve the problem. </div>' }]
      expect(self).to receive(:planning_fields_attachments).exactly(@planning_items.length).time
      render_planning_fields(Account.current.itil_changes.first)
    end

    it 'should do change_field_form_value' do
      change = create_change(category: 'Hardware')
      field = create_custom_field('change', { name: 'category', field_type: 'default_category' }) # why are we creating a new field here? can we use the existing default one?
      expect(change_field_form_value(field, change)).to eq({ category_val: 'Hardware' })
    end
    it 'should return nested values change_field_form_value' do
      change = create_change
      field = create_custom_field('change', { name: 'category', field_type: 'nested_field' })
      second_level_name = Faker::Lorem.characters(number: 30)
      third_level_name = Faker::Lorem.characters(number: 30)
      allow(change).to receive(:safe_send).with(field.nested_levels[0][:name]).and_return(second_level_name)
      allow(change).to receive(:safe_send).with(field.nested_levels[1][:name]).and_return(third_level_name)
      result = change_field_form_value(field, change)
      expect(result[:item_val]).to eq(third_level_name)
      expect(result[:subcategory_val]).to eq(second_level_name)
    end

    it 'generate_form_elements' do
      allow_any_instance_of(Support::ChangesHelper).to receive(:action_name).and_return('new')
      allow_any_instance_of(Support::ChangesHelper).to receive(:current_portal).and_return(@portal)
      @item = create_change
      allow(@item).to receive(:errors).and_return([Faker::Lorem.characters(number: 30)])
      field = @account.change_fields_from_cache.find { |field| field.name == 'status' }
      allow(field).to receive(:visible_status_choices).and_return([@account.itil_statuses.first])
      allow_any_instance_of(Support::ChangesHelper).to receive(:rfc_enabled_fields).and_return([field])
      create_custom_field_with_meta(field)
      expect(self).to receive(:construct_itil_field_element)
      result = generate_form_elements(nil)
      expect(result[0]).to eq(field)
      # can we verify whether construct_itil_field_element is called or not?
    end
    it 'generate_form_elements' do
      # change name
      allow_any_instance_of(Support::ChangesHelper).to receive(:current_portal).and_return(@portal)
      field = @account.change_fields_from_cache.find { |field| field.name == 'requester' }
      allow_any_instance_of(Support::ChangesHelper).to receive(:rfc_enabled_fields).and_return([field])
      @item = create_change
      allow(@item).to receive(:errors).and_return([Faker::Lorem.characters(number: 30)])
      allow(field).to receive(:helptext).and_return(false)
      expect(self).not_to receive(:construct_itil_field_element)
      result = helper.generate_form_elements(nil)
      result.each do |field|
        expect(field.field_options[:meta][:visible_in_portal]).to eq(true)
      end
    end

    describe '#construct_itil_field_element' do
      before do
        @account.make_current
        allow_any_instance_of(Support::ChangesHelper).to receive(:current_account).and_return(Account.current)
        allow_any_instance_of(Support::ChangesHelper).to receive(:msp_enabled?).and_return(true)
        allow(Support::ChangesHelper).to receive(:render).and_return('rendered_content')

        @field = @account.change_fields_from_cache.find { |field| field.name == 'requester' }
        @item = create_change
        @field_label = @field.is_default_field? ? I18n.t("itil.change.fields.#{@field.name}") : @field.label
      end

      context 'url check for requester field when populate_users is enabled' do
        it 'when populate_users is enabled and returns the requester search autocomplete path' do
          allow(@field).to receive(:field_options).and_return({ meta: { populate_users: true } })
          result = helper.construct_itil_field_element(nil, :itil_change, @field, @field_label, 'requester', true, '', '', true, true, @item)
          expect(result.include?(search_autocomplete_requesters_path)).to be_truthy
        end

        it 'when populate_users is disabled and returns the itil agents search autocomplete path' do
          allow(@field).to receive(:field_options).and_return(nil)
          result = helper.construct_itil_field_element(nil, :itil_change, @field, @field_label, 'requester', true, '', '', true, true, @item)
          expect(result.include?(itil_agents_search_autocomplete_index_path)).to be_truthy
        end

        it 'for ticket field and returns the itil agents search autocomplete path' do
          requester_field = @account.ticket_fields_from_cache.detect { |f| f.name == 'requester' }
          @field_label = requester_field.is_default_field? ? I18n.t("itil.change.fields.#{requester_field.name}") : requester_field.label
          result = helper.construct_itil_field_element(nil, :itil_change, requester_field, @field_label, 'requester', true, '', '', true, true, @item)
          expect(result.include?(itil_agents_search_autocomplete_index_path)).to be_truthy
        end
      end
    end

    it 'generate_form_elements when editable_in_portal is false' do
      @item = create_change
      allow(@item).to receive(:errors).and_return([Faker::Lorem.characters(number: 30)])
      field = @account.change_fields_from_cache.find { |field| field.name == 'status' }
      allow_any_instance_of(Support::ChangesHelper).to receive(:rfc_enabled_fields).and_return([field])
      expect(self).not_to receive(:construct_itil_field_element)
      create_custom_field_with_meta(field, { editable_in_portal: false, required_in_portal: false })
      # field_options = field.field_options
      # field_options[:meta] = field_options[:meta] || {}
      # field_options[:meta][:editable_in_portal] = false
      # field_options[:meta][:required_in_portal] = false
      # field.send(:write_attribute, :field_options, field_options.to_json)

      result = helper.generate_form_elements(nil)
      result.each do |field|
        expect(field.field_options[:meta][:visible_in_portal]).to eq(true)
      end
      # Same here, can we verify whether construct_itil_field_element is not called in case of editable_in_portal is false
    end

    it 'should return current department filter' do
      filter = Faker::Number.number(digits: 1)
      session[:wf_change_dept_filter] = filter
      expect(helper.curr_department_filter).to eq(filter)
    end

    it 'should return me when change department filter is 0' do
      allow_any_instance_of(Support::ChangesHelper).to receive(:curr_department_filter).and_return(0) # use constant here
      expect(helper.changes_raised_by).to eq(t('ticket.myself')) # add translation here
    end

    it 'should return me when change department filter is -1' do
      allow_any_instance_of(Support::ChangesHelper).to receive(:curr_department_filter).and_return(-1) # use constant here
      expect(helper.changes_raised_by).to eq(t('all')) # same here
    end

    it 'should return the name of the department that raised the change' do
      dept_id = @account.departments.first.id
      dept_name = @account.departments.first.name
      @new_user = add_agent(@account, role_ids: [@account.roles.account_admin_role.id], active: 1)
      @new_user.department_users.create(department_id: dept_id)
      @new_user.make_current
      allow_any_instance_of(Support::ChangesHelper).to receive(:curr_department_filter).and_return(dept_id)
      expect(changes_raised_by).to eq(dept_name)
      # can we also write one more case for, if user_departments_as_hash is not having current_department_filter return Me.
    end

    it 'should return dropdown of department list' do
      allow_any_instance_of(Support::ChangesHelper).to receive(:curr_department_filter).and_return(-1)
      allow_any_instance_of(Support::ChangesHelper).to receive(:filter_support_changes_path).and_return('/support/changes/filter')
      expect(user_department_list).to include(t('ticket.myself'))
    end

    it 'should sort' do
      allow_any_instance_of(Support::ChangesHelper).to receive(:filter_support_changes_path).and_return('/support/changes/filter')
      expect(helper.change_sorting).to include(Change::Filter.portal_sort_field_options[0][0])
    end

    it 'listable property should exculde fields other than default_description, default_subject, default_agent' do
      expect(helper.listable_property?('default_description')).to eq(false)
      expect(helper.listable_property?('default_requester')).to eq(true)
    end

    describe 'change_form_element' do
      before(:each) do
        helper.extend(SupportHelper)
        allow_any_instance_of(Support::ChangesHelper).to receive(:current_account).and_return(Account.current)
      end
      it 'should return without matching dom type' do
        field = create_custom_field('change', field_type: 'custom_text', field_options: { 'meta': { 'visible_in_portal': true, 'editable_in_portal': true, 'required_in_portal': false, 'visible_in_approvals_page': true, 'display_to_agents': false } })
        expect(helper.__send__(:change_form_element, nil, :itil_change, field)).to include(field.name)
      end

      it 'should render custom_content' do
        field = create_custom_field('change', field_type: 'custom_content')
        allow(field).to receive(:field_options).and_return({ 'content_details' => 'This is an &lt;example&gt; string.' })
        result = change_field_container(nil, :itil_change, field)
        # ActiveSupport::SafeBuffer.new(self)
        expect(result).to eq(' This is an  string.') # why are we adding empty space here(before This)?
      end

      it 'should return custom paragraph' do
        field = create_custom_field('change', field_type: 'custom_paragraph')
        result = helper.__send__(:change_field_container, nil, :itil_change, field)
        expect(result).to include('textarea')
        expect(result).to include(field.name)
      end
      it 'should return custom paragraph if fieldname is already defined' do
        field = create_custom_field('change', field_type: 'custom_paragraph')
        field_name = Faker::Lorem.characters
        allow_any_instance_of(Support::ChangesHelper).to receive(:field_name).and_return(field_name)
        allow(field_name).to receive(:blank).and_return(false)
        result = change_field_container(nil, :itil_change, field)
        expect(result).to include('textarea')
        expect(result).to include(field.name)
      end

      it 'should dropdown without placeholder default field' do
        @change = create_change
        field = @account.change_fields_from_cache.detect { |f| f.field_type == 'default_status' }
        result = helper.__send__(:change_form_element, nil, :itil_change, field, 2)
        expect(result).to include('dropdown')
        expect(result).to include(field.name)
      end

      it 'should dropdown without placeholder custom drop_down' do
        @change = create_change
        field = create_custom_field('change', field_type: 'custom_dropdown')
        allow(field).to receive(:placeholder).and_return(nil)
        result = helper.__send__(:change_form_element, nil, :itil_change, field, 2)
        expect(result).to include('dropdown')
        expect(result.include?(BLANK_VALUE)).to be true
      end

      it 'should dropdown workspaces in case of esm enhancement enabled' do
        allow_any_instance_of(Account).to receive(:ws_logo_from_cache).and_return({ 2 => { display_id: 2, logo_id: 2, name: 'IT', workspace_logo: nil, logo_present: false }, 1 => { display_id: 1, logo_id: 2, name: 'Global', workspace_logo: nil, logo_present: false } })
        field = create_custom_field('change', field_type: 'default_workspace')
        @change = create_change(workspace_id: 2)
        field_options = field.field_options
        field_options[:meta] = field_options[:meta] || {}
        field_options[:meta][:placeholder] = Faker::Lorem.word
        field.send(:write_attribute, :field_options, field_options.to_json)
        result = helper.__send__(:change_form_element, nil, :itil_change, field)
        expect(result).to include(field.placeholder)
      end

      it 'should render checkbox' do
        field = create_custom_field('change', field_type: 'custom_checkbox')
        result = helper.__send__(:change_field_container, nil, :itil_change, field)
        expect(result).to include('checkbox')
        expect(result).to include(field.name)
      end

      it 'should render checkbox when required is true' do
        field = create_custom_field('change', field_type: 'custom_checkbox')
        create_custom_field_with_meta(field)
        result = change_field_container(nil, :itil_change, field)
        expect(result).to include('checkbox')
        expect(result).to include(field.name)
        expect(result).to include('required')
      end

      it 'should custom date' do
        create_change
        field = create_custom_field('change', field_type: 'custom_date')
        create_custom_field_with_meta(field)
        result = helper.__send__(:change_field_container, nil, :itil_change, field, Time.zone.now)
        expect(result).to include(field.name)
        expect(result).to include('required')
      end

      it 'should custom date without required' do
        create_change
        field = create_custom_field('change', field_type: 'custom_date')
        create_custom_field_with_meta(field, { required_in_portal: false })
        result = helper.__send__(:change_field_container, nil, :itil_change, field, Time.zone.now)
        expect(result).to include(field.name)
        expect(result).to_not include('required')
      end

      it 'should include placeholder in blank option in custom drop_down field_type' do
        field = create_custom_field('change')
        create_pcr_field_mapping(@account.id, { workspace_id: Workspace.primary_workspace_display_id, type: Itil::ChangeField })
        Workspace.current.change_fields.reload
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Itil::ChangeField', workspace_id: Workspace.primary_workspace_display_id)
        field_options = field.field_options
        field_options[:meta] = field_options[:meta] || {}
        field_options[:meta][:placeholder] = Faker::Lorem.characters
        field.send(:write_attribute, :field_options, field_options.to_json)
        expect(helper.__send__(:change_form_element, nil, :itil_change, field).include?(field.placeholder)).to be true
      end

      it 'should render default_department ' do
        allow_any_instance_of(Support::ChangesHelper).to receive(:msp_content_change).and_return('No matching Department found')
        field = create_custom_field('change', field_type: 'default_department') # why do we need custom field, department is a default right?
        department = create_department
        @change = create_change
        allow_any_instance_of(Support::ChangesHelper).to receive(:department_search_enabled?).and_return(true)
        expect(helper.__send__(:change_form_element, nil, :itil_change, field, department.id)).to include('dropdown_blank')
      end

      it 'should render default_department if field_value is blank ' do
        allow_any_instance_of(Support::ChangesHelper).to receive(:msp_content_change).and_return('No matching Department found')
        field = create_custom_field('change', field_type: 'default_department')
        @change = create_change
        allow(@change).to receive(:new_record?).and_return(true)
        allow_any_instance_of(Account).to receive(:department_search_enabled?).and_return(true)
        expect(helper.__send__(:change_form_element, nil, :itil_change, field, [])).to include('dropdown_blank')
      end

      it 'should include placeholder value in blank option in lookup field' do
        field = create_change_lookup_field
        field_options = field.field_options
        field_options[:meta] = field_options[:meta] || {}
        field_options[:meta][:placeholder] = Faker::Lorem.characters
        field.send(:write_attribute, :field_options, field_options.to_json)
        expect(helper.__send__(:change_form_element, nil, :itil_change, field).include?(field.placeholder)).to be true
      end

      it 'should include placeholder value in blank option in default agent' do
        @change = create_change
        user = add_test_agent
        allow(@change).to receive(:responder).and_return(user)
        allow(user).to receive(:deactivated_agent?).and_return(true) # can we add a comment on why are we adding this line?
        field = @account.change_fields_from_cache.detect { |f| f.field_type == 'default_agent' }
        field_options = field.field_options
        field_options[:meta] = field_options[:meta] || {}
        field_options[:meta][:placeholder] = Faker::Lorem.characters
        field.send(:write_attribute, :field_options, field_options.to_json)
        expect(helper.__send__(:change_form_element, nil, :itil_change, field, 2).include?(field.placeholder)).to be true
      end

      it 'should include placeholder value in blank option in multiselect dropdown' do
        field = create_change_multiselect_dropdown_field
        field_options = field.field_options
        field_options[:meta] = field_options[:meta] || {}
        field_options[:meta][:placeholder] = Faker::Lorem.characters
        field.send(:write_attribute, :field_options, field_options.to_json)
        expect(helper.__send__(:change_form_element, nil, :itil_change, field).include?(field.placeholder)).to be true
      end

      it 'should not include placeholder value in blank option in multiselect dropdown' do
        field = create_change_multiselect_dropdown_field
        result = helper.__send__(:change_form_element, nil, :itil_change, field, [{ id: 123 }])
        expect(result).to include(field.name)
      end

      it 'should include blank for default group in case of no placeholder' do
        field = @account.change_fields_from_cache.detect { |f| f.field_type == 'default_group' }
        allow(field).to receive(:placeholder).and_return(nil)
        expect(helper.__send__(:change_form_element, nil, :itil_change, field).include?(BLANK_VALUE)).to be true
      end

      it 'should include placeholder for default group in case of no placeholder' do
        field = @account.change_fields_from_cache.detect { |f| f.field_type == 'default_group' }
        allow(field).to receive(:placeholder).and_return(Faker::Lorem.word)
        expect(helper.__send__(:change_form_element, nil, :itil_change, field).include?(field.placeholder)).to be true
      end

      [:placeholder, :level2_placeholder, :level3_placeholder].each do |ph|
        it "should render #{ph} if #{ph} present" do
          field = create_custom_field('change', { field_type: 'nested_field' })
          allow(field).to receive(ph).and_return(Faker::Lorem.word)
          expect(helper.__send__(:change_field_container, nil, :itil_change, field, Faker::Lorem.word).include?(field.send(ph))).to be true
        end

        it "should render blank space if no #{ph} present" do
          field = create_custom_field('change', { field_type: 'nested_field' })
          allow(field).to receive(ph).and_return(nil)
          expect(helper.__send__(:change_field_container, nil, :itil_change, field).include?(BLANK_VALUE)).to be true
        end

        it "should render blank space if no #{ph} present if field value is hash" do
          field = create_custom_field('change', { field_type: 'nested_field' })
          allow(field).to receive(ph).and_return(nil)
          expect(helper.__send__(:change_field_container, nil, :itil_change, field, {}).include?(BLANK_VALUE)).to be true
        end

        it "should render blank space if no #{ph} present if field value is number" do
          field = create_custom_field('change', { field_type: 'nested_field' })
          allow(field).to receive(ph).and_return(nil)
          expect(helper.__send__(:change_field_container, nil, :itil_change, field, 1).include?(BLANK_VALUE)).to be true
        end
      end
    end
  end

  describe '#safe_note_body_html' do
    it 'returns empty string when note is nil' do
      expect(safe_note_body_html(nil)).to eq('')
    end

    it 'returns empty string when note body_html is blank' do
      note = OpenStruct.new(body_html: '')
      expect(safe_note_body_html(note)).to eq('')
    end

    it 'parses and returns normalized HTML for note body_html' do
      raw_html = '<div><span>hello</span></div>'
      note = OpenStruct.new(body_html: raw_html)
      expected = Nokogiri::HTML::DocumentFragment.parse(raw_html).to_html
      expect(safe_note_body_html(note)).to eq(expected)
    end
  end

  def build_attachment(change)
    attachment = @account.attachments.build(content: ActionDispatch::Http::UploadedFile.new(filename: +'image.gif', tempfile: File.new(Rails.root.join('spec/fixtures/files/image.gif'))), attachable_id: change.id)
    attachment.save
    attachment
  end

  def create_custom_field_with_meta(field, params = {})
    field_options = field.field_options
    field_options[:meta] = field_options[:meta] || {}
    field_options[:meta][:editable_in_portal] = params.include?(:editable_in_portal) ? params[:editable_in_portal] : true
    field_options[:meta][:required_in_portal] = params.include?(:required_in_portal) ? params[:required_in_portal] : true
    field.send(:write_attribute, :field_options, field_options.to_json)
  end
end
