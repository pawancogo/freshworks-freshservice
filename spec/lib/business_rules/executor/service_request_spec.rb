# frozen_string_literal: true
require 'spec_helper'

describe BusinessRules::Executor::ServiceRequest do
  include Catalog::ItemHelper

  before_all { BusinessRule.delete_all }

  context 'service request BR execution' do
    before(:each) do
      @rules_array = []
      @cond_data = [{'name' => %W(status), 'property' => 'hide'}]
      @action_data = {'action' => [{'name' => ['sample_field'], 'property' => 'enable'},
      {'name' => ['sample_field'], 'property' => 'disable'}, {'name' => ['sample_field'], 'property' => 'mandate'},
      {'name' => ['sample_field'], 'property' => 'unmandate'}, {'name' => ['sample_field'], 'property' => 'populate'},
      {'name' => ['sample_field'], 'property' => 'remove'}]}
      @br = test_br(@cond_data, @action_data)
      options = {context: :catalog_item}
      module_type = :service_request
      form_type = :new_form
      user_type = :requester
      module_br_klass = BusinessRules::Executor::ServiceRequest
      @item = create_service_item(Account.current.catalog_categories.last.id)
      @item.fields = [get_field({type: :nested_field})]
      @item.save!
      @service_request = create_service_request
      @requested_item = create_catalog_requested_item(@service_request.id, @item.id, 1)
      rule = {
        actor: :requester,
        page: :new_form,
        condition: @br.condition_data,
        action: @br.action_data,
        reverse: @br.reversible?,
        validation: @br.validation?,
        item_id: @br.item_id
      }
      @rules_array << rule
      @executor = module_br_klass.new(
        @service_request,
        {module_type: module_type,
            form_type: form_type,
            user_type: user_type,
            rule_type: :both},
        {},
        {},
        false,
        nil,
        options.merge(is_mobile: false))
    end
    after(:each) do
      @rules_array = nil
    end
    it 'should process condition block on reverse' do
      rules_array = @rules_array
      rules_array[0][:reverse] = true
      @executor.instance_variable_set(:@rule_list, rules_array)
      allow(@executor).to receive(:process_condition_block).and_return(false)
      allow(@executor).to receive(:process_actions).and_return(true)
      response = @executor.safe_send(:run_rules)
      expect(response).to eq(rules_array)
    end
    it 'should process action block' do
      @executor.instance_variable_set(:@rule_list, @rules_array)
      allow(@executor).to receive(:service_request_business_rules_conditions).and_return('any', @cond_data)
      allow(@executor).to receive(:process_condition_block).and_return(true)
      allow(@executor).to receive(:custom_item_field?).and_return(true)
      allow(@executor).to receive(:requested_item_field).and_return(@item.fields.last)
      @executor.instance_variable_set(:@required_field_state, {@item.id.to_s => {'sample_field' => {}}})
      allow_any_instance_of(RuleEngine::NestedCondition).to receive(:process_block).and_return(true)
      allow_any_instance_of(BusinessRules::ServiceRequestDropdownHandler).to receive(:dd_field_type).and_return(:custom_dropdown)
      allow_any_instance_of(BusinessRules::ServiceRequestDropdownHandler).to receive(:reconcile_choices).and_return([])
      response = @executor.safe_send(:process_actions, @action_data['action'], @item.id)
      expect(response).to eq(@action_data['action'])
      expect(@executor.required_field_state.dig(@item.id.to_s, 'sample_field', :editable)).to be(false)
      expect(@executor.required_field_state.dig(@item.id.to_s, 'sample_field', :mandatory)).to be(false)
      expect(@executor.required_field_state.dig(@item.id.to_s, 'sample_field', :populate)).to be(true)
      expect(@executor.required_field_state.dig(@item.id.to_s, 'sample_field', :remove)).to be(true)
      expect(@executor.required_field_state.dig(@item.id.to_s, 'sample_field', :remove_values).empty?).to be(true)
      expect(@executor.required_field_state.dig(@item.id.to_s, 'sample_field', :populate_values).nil?).to be(true)
      expect(@executor.required_field_state.dig(@item.id.to_s, 'sample_field', :dropdown_field_type)).to eq(:custom_dropdown)
    end

    it 'Should process action block with description check in newform' do
      Account.current.enable_service_request_description!
      @rules_array.first[:action]['action'] << {'name': ['description_html'], 'property': 'mandate'}.with_indifferent_access
      @executor = described_class.new(@service_request, {module_type:  :service_request, form_type: :new_form, user_type: :agent, rule_type: :client_side}, {}, {}, false, nil, {is_mobile: false})
      @executor.instance_variable_set(:@rule_list, @rules_array)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:custom_item_field?).and_return(false)
      @executor.safe_send(:process_actions,  @rules_array.first[:action]['action'], @item.id)
      expect(@executor.instance_variable_get(:@required_field_state)["#{@item.id}"]['description_html']).to eq({mandatory: true})
      ensure
        Account.current.clear_service_request_description!
    end

    it 'Should process validation block with description check in newform and throw disabled error' do
      Account.current.enable_service_request_description!
      @rules_array.first[:action]['action'] << {'name': ['description_html'], 'property': 'disable'}.with_indifferent_access
      @executor = described_class.new(@service_request, {module_type:  :service_request, form_type: :new_form, user_type: :agent, rule_type: :client_side}, {description: Faker::Lorem.characters(number: 10)}.with_indifferent_access, {}, false, nil, {is_mobile: false})
      @executor.instance_variable_set(:@rule_list, @rules_array)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:custom_item_field?).and_return(false)
      @executor.safe_send(:process_actions,  @rules_array.first[:action]['action'], @item.id)
      expect(@executor.instance_variable_get(:@required_field_state)["#{@item.id}"]['description_html']).to eq({editable: false})
      allow_any_instance_of(described_class).to receive(:requested_catalog_item_by_item_id).and_return(@requested_item)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:requested_item_field).and_return(nil)
      @executor.safe_send(:validate)
      expect(@service_request.errors.messages[:business_rules].first).to eq('Business Rules Violated - Description cannot be edited')
      ensure
        Account.current.clear_service_request_description!
    end

    it 'Should process validation block with description check in newform and throw mandate error' do
      Account.current.enable_service_request_description!
      @rules_array.first[:action]['action'] << {'name': ['description_html'], 'property': 'mandate'}.with_indifferent_access
      @executor = described_class.new(@service_request, {module_type:  :service_request, form_type: :new_form, user_type: :agent, rule_type: :client_side}, {}, {}, false, nil, {is_mobile: false})
      @executor.instance_variable_set(:@rule_list, @rules_array)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:custom_item_field?).and_return(false)
      @executor.safe_send(:process_actions,  @rules_array.first[:action]['action'], @item.id)
      expect(@executor.instance_variable_get(:@required_field_state)["#{@item.id}"]['description_html']).to eq({mandatory: true})
      allow_any_instance_of(described_class).to receive(:requested_catalog_item_by_item_id).and_return(@requested_item)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:requested_item_field).and_return(nil)
      @executor.safe_send(:validate)
      expect(@service_request.errors.messages[:business_rules].first).to eq('Business Rules Violated - Description is required')
      ensure
        Account.current.clear_service_request_description!
    end

    it 'Should process validation block with description check in newform and not throw mandate error if inline img is present' do
      params = { ticket_body_attributes: { description_html: '<div dir="ltr"> <img src="http://asd.com/asd.png" class="inline-image" data-id = "1030" data-store-type = "1" alt="Screenshot 2024-09-16 at 2.14.36.PM.png" width="542" height="215"><br> </div>  '.dup } }.with_indifferent_access
      Account.current.enable_service_request_description!
      @rules_array.first[:action]['action'] << {'name': ['description_html'], 'property': 'mandate'}.with_indifferent_access
      @executor = described_class.new(@service_request, { module_type:  :service_request, form_type: :new_form, user_type: :agent, rule_type: :client_side }, params, {}, false, nil, {is_mobile: false})
      @executor.instance_variable_set(:@rule_list, @rules_array)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:custom_item_field?).and_return(false)
      @executor.safe_send(:process_actions,  @rules_array.first[:action]['action'], @item.id)
      expect(@executor.instance_variable_get(:@required_field_state)["#{@item.id}"]['description_html']).to eq({mandatory: true})
      allow_any_instance_of(described_class).to receive(:requested_catalog_item_by_item_id).and_return(@requested_item)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:requested_item_field).and_return(nil)

      @executor.safe_send(:validate)
      expect(@service_request.errors.messages).to eq({})
    ensure
      Account.current.clear_service_request_description!
    end

    it 'Should process validation block with description check in newform and throw mandate error if inline img is not present' do
      params = { ticket_body_attributes: { description_html: '<div dir="ltr"> <p><style></style></p><br> </div>  '.dup } }.with_indifferent_access
      Account.current.enable_service_request_description!
      @rules_array.first[:action]['action'] << {'name': ['description_html'], 'property': 'mandate'}.with_indifferent_access
      @executor = described_class.new(@service_request, { module_type:  :service_request, form_type: :new_form, user_type: :agent, rule_type: :client_side }, params, {}, false, nil, {is_mobile: false})
      @executor.instance_variable_set(:@rule_list, @rules_array)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:custom_item_field?).and_return(false)
      @executor.safe_send(:process_actions,  @rules_array.first[:action]['action'], @item.id)
      expect(@executor.instance_variable_get(:@required_field_state)["#{@item.id}"]['description_html']).to eq({mandatory: true})
      allow_any_instance_of(described_class).to receive(:requested_catalog_item_by_item_id).and_return(@requested_item)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:requested_item_field).and_return(nil)

      @executor.safe_send(:validate)
      expect(@service_request.errors.messages[:business_rules].first).to eq('Business Rules Violated - Description is required')
    ensure
      Account.current.clear_service_request_description!
    end

    it 'Should process validation the newform and throw mandate error if attachments is not present' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      params = { attachments: { @item.id => [] } }
      @rules_array.first[:action]['action'] << {'name': ['attachment_ids'], 'property': 'mandate'}.with_indifferent_access
      @executor = described_class.new(@service_request, { module_type:  :service_request, form_type: :new_form, user_type: :agent, rule_type: :client_side }, params, {}, false, nil, { api_version: :v2, is_mobile: false })
      @executor.instance_variable_set(:@rule_list, @rules_array)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:custom_item_field?).and_return(false)
      allow_any_instance_of(described_class).to receive(:skip_field?).and_return(false)
      @executor.safe_send(:process_actions,  @rules_array.first[:action]['action'], @item.id)
      expect(@executor.instance_variable_get(:@required_field_state)["#{@item.id}"]['attachment_ids']).to eq({ mandatory: true })
      allow_any_instance_of(described_class).to receive(:requested_catalog_item_by_item_id).and_return(@requested_item)

      @executor.safe_send(:validate)
      expect(@service_request.errors.messages[:business_rules].first).to eq('Business Rules Violated - Attachment is required')
    end

    it 'Should process validation the newform and throw not throw error if attachments is present' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      params = { attachments: { @item.id => [123] } }
      @rules_array.first[:action]['action'] << {'name': ['attachment_ids'], 'property': 'mandate'}.with_indifferent_access
      @executor = described_class.new(@service_request, { module_type:  :service_request, form_type: :new_form, user_type: :agent, rule_type: :client_side }, params, {}, false, nil, { api_version: :v2, is_mobile: false })
      @executor.instance_variable_set(:@rule_list, @rules_array)
      allow_any_instance_of(BusinessRules::Helper::RequestedItemFieldHelper).to receive(:custom_item_field?).and_return(false)
      allow_any_instance_of(described_class).to receive(:skip_field?).and_return(false)
      @executor.safe_send(:process_actions,  @rules_array.first[:action]['action'], @item.id)
      expect(@executor.instance_variable_get(:@required_field_state)["#{@item.id}"]['attachment_ids']).to eq({ mandatory: true })
      allow_any_instance_of(described_class).to receive(:requested_catalog_item_by_item_id).and_return(@requested_item)

      @executor.safe_send(:validate)
      expect(@service_request.errors.messages).to eq({})
    end

    it 'should check attachment ids' do
      @executor.instance_variable_set(:@form_type, :edit_form)
      response = @executor.safe_send(:skip_field?, 'attachment_ids', @item.id)
      expect(response).to eq(true)
    end
    it 'should check attachment ids' do
      @executor.instance_variable_set(:@form_type, :edit_form)
      response = @executor.safe_send(:attachment_invisible?, @item.id)
      expect(response).to eq(true)
    end

    it 'should check attachment ids in sr' do
      @executor.instance_variable_set(:@form_type, :edit_form)
      response = @executor.safe_send(:sr_attachments?, 'attachment_ids', @item.id)
      expect(response).to eq(false)
    end

    it 'should check skip attachments when flag is enabled' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      @executor.instance_variable_set(:@form_type, :edit_form)
      options = @executor.instance_variable_get(:@options)
      options.merge!(api_version: :v1)
      @executor.instance_variable_set(:@options, options)
      response = @executor.safe_send(:skip_attachments?, @item.id)
      expect(response).to eq(true)
    end

    it 'should check skip attachments when the flag is enabled' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      @executor.instance_variable_set(:@form_type, :edit_form)
      response = @executor.safe_send(:skip_attachments?, @item.id)
      expect(response).to eq(true)
    end

    it 'should check attachment ids when flag is enabled' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      @executor.instance_variable_set(:@form_type, :edit_form)
      @item.attachment_visibility = true
      @item.save
      response = @executor.safe_send(:skip_field?, 'attachment_ids', @item.id)
      expect(response).to eq(nil)
    end

    it 'should check attachment ids when flag is enabled on create' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      @executor.instance_variable_set(:@form_type, nil)
      response = @executor.safe_send(:value_changed?, 'attachment_ids', [123], @requested_item)
      expect(response).to eq(true)
    end

    it 'should check attachment ids when flag is disabled on update' do
      allow(@executor).to receive(:attachments?).and_return(true)
      response = @executor.safe_send(:value_changed?, 'attachment_ids', [], @requested_item)
      expect(response).to eq(true)
    end
  end
  def test_br(cond_data, action_data)
    rule_data = {'action_data': {'action': cond_data}, 'condition_data': {'any': action_data}}
    business_rule = FactoryBot.build(:business_rule, name: Faker::Lorem.sentence(word_count: 3), rule_data: rule_data, flags: 0)
    business_rule.save(validate: false)
    business_rule
  end

  context('service request BR validation') do
    before(:each) do
      @service_request = create_service_request
      options = {context: :catalog_item}
      module_type = :service_request
      form_type = :new_form
      user_type = :requester
      @executor = BusinessRules::Executor::ServiceRequest.new(
        @service_request,
        {module_type: module_type,
            form_type: form_type,
            user_type: user_type,
            rule_type: :both},
            {"requested_for" => "test@freshservice.com", "cc_emails" => "testcc@freshservice.com"},
        {},
        false,
        nil,
        options.merge(is_mobile: false))
    end

    it 'alter field names should return requester for search_requester' do
      response = @executor.safe_send(:alter_field_names, %w(search_requester description))
      expect(response).to eq(%w(requester description))
    end

    it 'field value for requester should return from params' do
      response = @executor.safe_send(:field_value, "requester", {})
      expect(response).to eq("test@freshservice.com")

      response = @executor.safe_send(:field_value, "description_html", {})
      expect(response).to be(nil)
    end

    it 'field value for search_cc should return from params' do
      response = @executor.safe_send(:field_value, "search_cc", {})
      expect(response).to eq("testcc@freshservice.com")

      response = @executor.safe_send(:field_value, "description_html", {})
      expect(response).to be(nil)
    end

    it 'compute default value should return Current User email for requester field' do
      allow(User.current).to receive(:email).and_return("test@freshservice.com")
      response = @executor.safe_send(:compute_default_value, "requester", {})
      expect(response).to eq("test@freshservice.com")

      response = @executor.safe_send(:compute_default_value, "description_html", {})
      expect(response).to eq('')
    end

    it 'compute default value should return empty for search_cc field' do
      allow(User.current).to receive(:email).and_return("test@freshservice.com")
      response = @executor.safe_send(:compute_default_value, "search_cc", {})
      expect(response).to eq('')

      response = @executor.safe_send(:compute_default_value, "description_html", {})
      expect(response).to eq('')
    end

    context 'action_based_br_validations' do
      context 'for action field with options set' do
        let(:options) { { br_action_explicit_verify: 'add_service_item' } }
        let(:executor) { described_class.new(@service_request, {}, {}, nil, false, nil, options) }
        it 'returns true' do
          expect(executor.send(:action_based_br_validation?, 'add_service_item')).to eq(true)
        end
      end

      context 'for action field without options set' do
        let(:executor) { described_class.new(@service_request, {}, {}, nil, false, nil, {}) }
        it 'returns nil' do
          expect(executor.send(:action_based_br_validation?, 'add_service_item')).to eq(nil)
        end
      end

      context 'action_based_br_validations execution for not an action field' do
        let(:executor) { described_class.new(@service_request, {}, {}, nil, false, nil, {}) }

        it 'returns false' do
          expect(executor.send(:action_based_br_validation?, 'some_other_action')).to eq(false)
        end
      end
    end
  end
end
