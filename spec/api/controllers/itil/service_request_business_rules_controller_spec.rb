# frozen_string_literal: true
require 'spec_helper'
require(Rails.root.join('components/multi_lingual/spec/helpers/multi_lingual/translations_helper.rb'))
module Itil
  RSpec.describe ServiceRequestBusinessRulesController, type: :controller, v2_controller: true do
    include Catalog::ItemHelper
    include BusinessRules::Constants
    include MultiLingual::TranslationsHelper
    def wrap_cname(params = {})
      { service_request_business_rule: params }
    end
    before do
      setup
      common_setup
    end
    def common_setup
      stub_private_api
      @account.make_current
      @account.reload.features.business_rules.create unless @account.reload.features_included?(:business_rules)
    end

    it "negative scoper" do

      get(:index, controller_params(workspace_id: Workspace.primary_workspace_display_id))
      assert_response(200)
    end
    def request_params
      super.merge(type: :service_request)
    end
    it "show br" do
      get(:show, controller_params(id: business_rule.id))
      assert_response(200)
    end
    it "featureless account" do
      begin
        (allow_any_instance_of(Account).to receive(:business_rules_enabled?).and_return(false)
        expect_any_instance_of(Account).to receive(:business_rules_enabled?).once
        post(:create, construct_params(business_rule_params))
        assert_response(403))
      ensure

      end
    end
    it "filter comp" do
      get(:filter_component_source_data, controller_params(item_id: service_item.id, modules: (%w[service_request current_user current_entity])))
      assert_includes(response.body, "current_user")
      assert_response(200)
    end
    it "stringify values" do
      test_object = Object.new.extend(Support::Tickets::BusinessRulesMethods)
      expect(test_object.safe_send(:stringify_values, string: "1").dig(:string).is_a?(String)).to(eq(true))
      expect(test_object.safe_send(:stringify_values, number: 1).dig(:number).is_a?(String)).to(eq(true))
      expect(test_object.safe_send(:stringify_values, array: ([1])).dig(:array).first.is_a?(String)).to(eq(true))
    end
    it "fetch users" do
      test_object = Object.new.extend(BusinessRules::FilterComponentHelper)
      expect(test_object.safe_send(:fetch_users, @account.users.first.id).present?).to(eq(true))
      expect(test_object.safe_send(:fetch_users, @account.users.first.id).is_a?(Hash)).to(eq(true))
    end
    it "sr rules mobile scoper" do
      category = create_service_category
      item1 = create_service_item_with_custom_nested_fields(category.id)
      item2 = create_service_item_with_dynamic_section(category.id)
      br1 = create_br(item_id: item1.id, state: ::BusinessRules::Constants::STATE[:active])
      br2 = create_br(item_id: item2.id, state: ::BusinessRules::Constants::STATE[:active])
      allow_any_instance_of(Itil::ServiceRequestBusinessRulesController).to receive(:is_native_mobile?).and_return(true)
      item_ids = "#{item1.id},#{item2.id}"
      get(:filtered_index, controller_params(user_type: "agent", item_ids: item_ids))
      assert_response(200)
      response_body = JSON.parse(response.body)
      expect(response_body.key?("business_rule")).to(eq(true))
      expect(response_body.dig("business_rule").is_a?(Array)).to(eq(true))
      expect(response_body.dig("business_rule").length.eql?(4)).to(eq(true))
      expect(response_body.dig("fields_by_item").present?).to(eq(true))
      expect(response_body.dig("fields_by_item").key?(item1.id.to_s)).to(eq(true))
      expect(response_body.dig("fields_by_item").key?(item2.id.to_s)).to(eq(true))
      [br1, br2, item1, item2, category].each { |entity| entity.destroy }
    end

    it 'filtered index success esm' do
      begin
        category = create_service_category
        item1 = create_service_item_with_custom_nested_fields(category.id)
        br1 = create_br(item_id: item1.id, state: ::BusinessRules::Constants::STATE[:active])
        allow_any_instance_of(Itil::ServiceRequestBusinessRulesController).to receive(:is_native_mobile?).and_return(true)
        item_ids = "#{item1.id}"
        controller_params = controller_params(user_type: 'agent', item_ids: item_ids)
        get(:filtered_index, params: controller_params[:params])
        assert_response(200)
        response_body = JSON.parse(response.body)
        expect(response_body.key?('business_rule')).to(eq(true))
        expect(response_body.dig('business_rule').is_a?(Array)).to(eq(true))
        expect(response_body.dig('business_rule').length.eql?(2)).to(eq(true))
        expect(response_body.dig('fields_by_item').present?).to(eq(true))
        expect(response_body.dig('fields_by_item').key?(item1.id.to_s)).to(eq(true))
        [br1, item1, category].each { |entity| entity.destroy }
            end
    end

    it 'filtered index success esm with multiple ids' do
      begin
        allow_any_instance_of(Workspace).to receive(:ticket_types_from_cache).and_return(Account.current.ticket_types_from_cache)
        category = create_service_category
        item1 = create_service_item_with_custom_nested_fields(category.id)
        item2 = create_service_item_with_dynamic_section(category.id)
        br1 = create_br(item_id: item1.id, state: ::BusinessRules::Constants::STATE[:active])
        br2 = create_br(item_id: item2.id, state: ::BusinessRules::Constants::STATE[:active])
        allow_any_instance_of(Itil::ServiceRequestBusinessRulesController).to receive(:is_native_mobile?).and_return(true)
        item_ids = "#{item1.id},#{item2.id}"
        controller_params = controller_params(user_type: 'agent', item_ids: item_ids)
        get(:filtered_index, params: controller_params[:params])
        assert_response(200)
        response_body = JSON.parse(response.body)
        expect(response_body.key?('business_rule')).to(eq(true))
        expect(response_body.dig('business_rule').is_a?(Array)).to(eq(true))
        expect(response_body.dig('business_rule').length.eql?(4)).to(eq(true))
        expect(response_body.dig('fields_by_item').present?).to(eq(true))
        expect(response_body.dig('fields_by_item').key?(item1.id.to_s)).to(eq(true))
        expect(response_body.dig('fields_by_item').key?(item2.id.to_s)).to(eq(true))
        [br1, br2, item1, item2, category].each { |entity| entity.destroy }
            end
    end

    it 'filtered index success esm without item_ids' do
      begin
        allow_any_instance_of(Itil::ServiceRequestBusinessRulesController).to receive(:is_native_mobile?).and_return(true)
        controller_params = controller_params(user_type: 'agent')
        get(:filtered_index, params: controller_params[:params])
        assert_response(200)
            end
    end

    describe '#custom translation support' do

      def custom_translation
        translation_data = {
          'custom dropdown catalog item field english' => 'custom dropdown catalog item field french',
          'custom multiselect dropdown catalog item field english' => 'custom multiselect dropdown catalog item field french',
          'Choice 1 english' => 'Choice 1 french',
          'Choice 2 english' => 'Choice 2 french',
          'Choice 3 english' => 'Choice 3 french',
          'custom nested field level 1' => 'custom nested field level 1 french',
          'custom nested field level 2' => 'custom nested field level 2 french',
          'custom nested field level 3' => 'custom nested field level 3 french',
          'category 1' => 'category 1 french',
          'category 2' => 'category 2 french',
          'subcategory 1' => 'subcategory 1 french',
          'subcategory 2' => 'subcategory 2 french',
          'item 1' => 'item 1 french',
          'item 2' => 'item 2 french',
          'custom catalog item lookup field' => 'custom catalog item lookup field french',
          'custom content field english' => 'custom content field french'
        }.freeze
        translation_data
      end

      before_all do
        # enable custom translation for an account
        Account.current.features.custom_translations.create
        Account.current.account_managers.first.make_current
        Account.current.features.business_rules.create unless Account.current.reload.features_included?(:business_rules)
        # set current user language as french
        current_user = User.current
        current_user.language = 'fr'
        current_user.save!
        # set locale as well
        I18n.locale = User.current&.language
      end

      after(:all) do
        current_user = User.current
        current_user.language = 'en'
        current_user.save!
        # reset locale
        I18n.locale = User.current&.language
      end

      it 'should return translated label with choice for custom dropdown field' do
        allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
          custom_translation[field.label] || field.label
        end
        allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
          custom_translation[arg[:choice_value]] || arg[:choice_value]
        end
        choices_data = [{value: 'Choice 1 english', position: 0}, {value: 'Choice 2 english', position: 1}, {value: 'Choice 3 english', position: 2}]
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        item = create_service_item_with_custom_dropdown_fields(category.id, {label_value: 'custom dropdown catalog item field english', choices: choices_data})
        custom_drop_field = item.all_custom_fields.select { |f| f.label == 'custom dropdown catalog item field english' }.first
        get(:filter_component_source_data, params: controller_params(item_id: item.id, modules: (%w[service_request current_user current_entity]))[:params])
        parsed_response = JSON.parse(response.body)
        sr_response = parsed_response.find { |mod| mod['name'] == 'service_request' }
        parsed_res_dropdown_field = sr_response['choices'].find { |f| f['name'] == custom_drop_field.name }
        expect(parsed_res_dropdown_field['label']).to eql(custom_translation[custom_drop_field.label])
        parsed_res_dropdown_field_choices = parsed_res_dropdown_field['choices'].values
        choices_data.each do |ch_data|
          expect(custom_translation[ch_data[:value]].in?(parsed_res_dropdown_field_choices)).to(be(true))
        end
      end

      it 'should return translated label for content field' do
        allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
          custom_translation[field.label] || field.label
        end
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        item = create_service_item_with_content_field(category.id, {label_value: 'custom content field english'})
        custom_content_field = item.all_custom_fields.select { |f| f.label == 'custom content field english' }.first
        get(:filter_component_source_data, params: controller_params(item_id: item.id, modules: (%w[service_request current_user current_entity]))[:params])
        parsed_response = JSON.parse(response.body)
        sr_response = parsed_response.find { |mod| mod['name'] == 'service_request' }
        parsed_res_content_field = sr_response['choices'].find { |f| f['name'] == custom_content_field.name }
        expect(parsed_res_content_field['label']).to eql(custom_translation[custom_content_field.label])
      end

      it 'should return translated label with choice for custom multiselect dropdown field' do
        allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
          custom_translation[field.label] || field.label
        end
        allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
          custom_translation[arg[:choice_value]] || arg[:choice_value]
        end
        choices_data = [{value: 'Choice 1 english', position: 0}, {value: 'Choice 2 english', position: 1}, {value: 'Choice 3 english', position: 2}]
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        item = create_service_item_with_multiselect_dropdown_field(category.id, {label: 'custom multiselect dropdown catalog item field english', choices: choices_data})
        custom_ms_drop_field = item.all_custom_fields.select { |f| f.label == 'custom multiselect dropdown catalog item field english' }.first
        get(:filter_component_source_data, params: controller_params(item_id: item.id, modules: (%w[service_request current_user current_entity]))[:params])
        parsed_response = JSON.parse(response.body)
        sr_response = parsed_response.find { |mod| mod['name'] == 'service_request' }
        parsed_res_ms_dropdown_field = sr_response['choices'].find { |f| f['name'] == custom_ms_drop_field.name }
        expect(parsed_res_ms_dropdown_field['label']).to eql(custom_translation[custom_ms_drop_field.label])
        parsed_res_ms_dropdown_field_choices = parsed_res_ms_dropdown_field['choices'].values
        choices_data.each do |ch_data|
          expect(custom_translation[ch_data[:value]].in?(parsed_res_ms_dropdown_field_choices)).to(be(true))
        end
      end

      it 'should return translated label with choice for custom nested field' do
        allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
          custom_translation[field.label] || field.label
        end
        allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
          custom_translation[arg[:choice_value]] || arg[:choice_value]
        end
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        field_options = {label_value: 'custom nested catalog item field english', level0_field_name: 'custom nested field level 1', level1_field_name: 'custom nested field level 2', level2_field_name: 'custom nested field level 3'}
        item = create_service_item_with_custom_nested_fields(category.id, field_options)
        level1_field = item.all_custom_fields.select { |f| f.label == field_options[:level0_field_name] }.first
        get(:filter_component_source_data, params: controller_params(item_id: item.id, modules: (%w[service_request current_user current_entity]))[:params])
        parsed_response = JSON.parse(response.body)
        sr_response = parsed_response.find { |mod| mod['name'] == 'service_request' }
        level2_field = level1_field.fields.first
        level3_field = level2_field.fields.first
        nested_field_level_1_response = sr_response['choices'].find { |f| f['name'] == level1_field.name }
        nested_field_level_2_response = sr_response['choices'].find { |f| f['name'] == level2_field.name }
        nested_field_level_3_response = sr_response['choices'].find { |f| f['name'] == level3_field.name }
        expect(nested_field_level_1_response['label']).to eql(custom_translation[level1_field.label])
        expect(nested_field_level_2_response['label']).to eql(custom_translation[level2_field.label])
        expect(nested_field_level_3_response['label']).to eql(custom_translation[level3_field.label])
        nested_field_level_1_choices = nested_field_level_1_response['choices'].values
        nested_field_level_2_choices = nested_field_level_2_response['choices'].values
        nested_field_level_3_choices = nested_field_level_3_response['choices'].values
        ['category 1', 'category 2'].each do |ch|
          expect(custom_translation[ch].in?(nested_field_level_1_choices)).to(be(true))
        end
        ['subcategory 1', 'subcategory 2'].each do |ch|
          expect(custom_translation[ch].in?(nested_field_level_2_choices)).to(be(true))
        end
        ['item 1', 'item 2'].each do |ch|
          expect(custom_translation[ch].in?(nested_field_level_3_choices)).to(be(true))
        end
      end

      it 'should return translated label with choice for custom nested field with 2 levels' do
        allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_wrap_original do |_method, field|
          custom_translation[field.label] || field.label
        end
        allow_any_instance_of(Catalog::ItemFormField).to receive(:translate_choice_value).and_wrap_original do |_method, arg|
          custom_translation[arg[:choice_value]] || arg[:choice_value]
        end
        category = create_service_category(nil, workspace_id: Workspace.current.display_id)
        field_options = { level0_field_name: 'custom nested field level 1', level1_field_name: 'custom nested field level 2'}
        item = create_service_item_with_two_level_nested_fields(category.id, field_options)
        level1_field = item.all_custom_fields.select { |f| f.label == field_options[:level0_field_name] }.first
        get(:filter_component_source_data, params: controller_params(item_id: item.id, modules: (%w[service_request current_user current_entity]))[:params])
        parsed_response = JSON.parse(response.body)
        sr_response = parsed_response.find { |mod| mod['name'] == 'service_request' }
        level2_field = level1_field.fields.first
        nested_field_level_1_response = sr_response['choices'].find { |f| f['name'] == level1_field.name }
        nested_field_level_2_response = sr_response['choices'].find { |f| f['name'] == level2_field.name }
        expect(nested_field_level_1_response['label']).to eql(custom_translation[level1_field.label])
        expect(nested_field_level_2_response['label']).to eql(custom_translation[level2_field.label])
      end
    end

    describe 'translation turned off helper method specs' do

      context 'catalog item field choices_hash method with translation flag false' do

        it 'custom multiselect dropdown field choices should not be translated' do
          choices_data = [{value: 'Choice 1 english', position: 0}, {value: 'Choice 2 english', position: 1}, {value: 'Choice 3 english', position: 2}]
          category = create_service_category(nil, workspace_id: Workspace.current.display_id)
          item = create_service_item_with_multiselect_dropdown_field(category.id, {label: 'custom multiselect dropdown catalog item field english', choices: choices_data})
          custom_ms_drop_field = item.all_custom_fields.select { |f| f.label == 'custom multiselect dropdown catalog item field english' }.first
          res = custom_ms_drop_field.choices_hash
          choices_data.each do |ch_data|
            expect(ch_data[:value].in?(res.values)).to(be(true))
          end
        end

        it 'custom nested field choices should not be translated' do
          field_options = {label_value: 'custom nested catalog item field english', level0_field_name: 'custom nested field level 1', level1_field_name: 'custom nested field level 2', level2_field_name: 'custom nested field level 3'}
          category = create_service_category(nil, workspace_id: Workspace.current.display_id)
          item = create_service_item_with_custom_nested_fields(category.id, field_options)
          level1_field = item.all_custom_fields.select { |f| f.label == field_options[:level0_field_name] }.first
          res = level1_field.choices_hash
          ['category 1', 'category 2'].each do |ch_data|
            expect(ch_data.in?(res.values)).to(be(true))
          end
        end

        it 'custom dropdown field choices should not be translated' do
          choices_data = [{value: 'Choice 1 english', position: 0}, {value: 'Choice 2 english', position: 1}, {value: 'Choice 3 english', position: 2}]
          category = create_service_category(nil, workspace_id: Workspace.current.display_id)
          item = create_service_item_with_custom_dropdown_fields(category.id, {label_value: 'custom dropdown catalog item field english', choices: choices_data})
          custom_drop_field = item.all_custom_fields.select { |f| f.label == 'custom dropdown catalog item field english' }.first
          res = custom_drop_field.choices_hash
          choices_data.each do |ch_data|
            expect(ch_data[:value].in?(res.values)).to(be(true))
          end
        end
      end
    end

    describe  'translated content field label' do

      context  'multilingual feature enabled ' do
        it 'should return the actual label name if translation not provided for content field' do
          allow_any_instance_of(Catalog::MultiLingual::ItemTranslation).to receive(:translate_field_label).and_return(nil)
          category = create_service_category(nil, workspace_id: Workspace.current.display_id)
          item = create_service_item_with_content_field(category.id)
          custom_content_field = item.all_custom_fields.find(&:content_field?)
          translated_content_label = custom_content_field.translated_content_field_label
          expect(translated_content_label).to eql(custom_content_field.field_options['content_name'])
        end
      end
    end

    private

    # rubocop:enable Metrics/AbcSize
    def business_rule
      (@account.business_rules.by_module(:service_request).last or create_br)
    end
    def create_br(params = {})
      business_rule = Account.current.business_rules.new
      business_rule.item_id = (params[:item_id] or service_item.id)
      business_rule.name = Faker::Lorem.words(number: 10).join(" ")
      business_rule.description = Faker::Lorem.paragraph
      business_rule.module_type = ::BusinessRules::Constants::MODULE_TYPE[:service_request]
      business_rule.user_type = ::BusinessRules::Constants::USER_TYPE[:agent]
      business_rule.form_type = ::BusinessRules::Constants::FORM_TYPE[:new_form]
      business_rule.rule_data = { condition_data: ({ any: nil }), action_data: ({ action: nil }) }
      business_rule.state = (params[:state] or ::BusinessRules::Constants::STATE[:draft])
      business_rule.flags = 1
      business_rule.rule_type = ::BusinessRules::Constants::RULE_TYPE[:client_side]
      business_rule.position = (Account.current.business_rules.maximum(:position).to_i + 1)
      business_rule.tap(&:save)
    end
    def business_rule_params(options = {})
      { name: options.fetch(:name, Faker::Lorem.words(number: 10).join(" ")), item_id: service_item.id, description: options.fetch(:description, Faker::Lorem.paragraph), module_type: "service_request", user_type: options.fetch(:user_type, "agent"), form_type: options.fetch(:form_type, "new_form"), is_reversible: options.fetch(:is_reversible, true), is_validation: options.fetch(:is_validation, false), condition_data: options.fetch(:condition_data, any: nil), action_data: options.fetch(:action_data, action: nil), state: options.fetch(:state, "draft"), rule_type: options.fetch(:rule_type, "client_side") }
    end
    def service_item
      sr = @account.catalog_items.last
      sr.item_type = 2
      sr.fields = [get_field(type: :custom_multi_select_dropdown), get_field(type: :custom_static_rich_text)]
      sr.save!
      sr
    end
  end
end
