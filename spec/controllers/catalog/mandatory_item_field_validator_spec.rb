# frozen_string_literal: true
RSpec.describe Catalog::MandatoryItemFieldValidator do
  include Catalog::ItemHelper

  setup :activate_authlogic

  before_all do
    @category = create_service_category
  end

  def params(item, user_params)
    @para = {
      'requested_for' => Faker::Internet.email,
      'requested_item_values' => {
        item.display_id.to_s => {
            'requested_item_value_attributes' => {
                item.required_requester_fields.map(&:name)[0].to_s => user_params[0],
                item.required_requester_fields.map(&:name)[1].to_s => user_params[1],
                item.required_requester_fields.map(&:name)[2].to_s => user_params[2]
    }}}}
  end

  def create_business_rule_for_item(item, state_type)
    @business_rule = Account.current.business_rules.new
    @business_rule.name = Faker::Lorem.words(number: 10).join(' ')
    @business_rule.description = Faker::Lorem.paragraph
    @business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:service_request]
    @business_rule.user_type = BusinessRules::Constants::USER_TYPE[:both]
    @business_rule.form_type = 3
    @business_rule.rule_data = {'action_data': {'action': [{'name': ['attachment_ids'], 'property': 'show'}]}, 'condition_data': {'any': [{'name': 'cost', 'value': '230', 'operator': 'is', 'field_type': 'cost', 'evaluate_on': 'service_request'}, {'name': 'last_name', 'value': 'mail', 'operator': 'is', 'field_type': 'default_last_name', 'evaluate_on': 'requester'}, {'name': 'first_name', 'value': 'sam', 'operator': 'is', 'field_type': 'default_first_name', 'evaluate_on': 'requester'}]}}
    @business_rule.state = state_type
    @business_rule.flags = 1
    @business_rule.rule_type = 1
    @business_rule.position = 1
    @business_rule.item_id = item.id
    @business_rule.save!
  end

  describe '#call' do
    context 'item has business rule' do
      it 'should validate item if business rule is not active' do
        item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox]})
        create_business_rule_for_item(item, 2)
        Account.current.business_rules.where(item_id: item.id).find_each { |br| br.update!(state: BusinessRules::Constants::STATE[:inactive]) }
        allow_any_instance_of(Catalog::MandatoryItemFieldValidator).to receive(:business_rule_present?).and_return(false)
        expect(Catalog::MandatoryItemFieldValidator.new(params: params(item, %w[text1 text2]), item: item).call).to be false
      end

      it 'should not validate item if business rule is active' do
        item = create_service_item(@category.id)
        create_business_rule_for_item(item, 3)
        expect(Catalog::MandatoryItemFieldValidator.new(params: {'requested_item_values': {'89204' => {}}}, item: item).call).to be true
      end
    end

    context 'error' do
      it 'should not break program thread and return true' do
        expect(Catalog::MandatoryItemFieldValidator.new(params: {'requested_for' => Faker::Internet.email}, item: '').call).to be true
      end
    end

    context 'item does not have business rule' do
      it 'should not validate fields if item does not have any mandatory field' do
        item = create_service_item(@category.id)
        expect(Catalog::MandatoryItemFieldsPresent.new(params: {'requested_item_values': {"#{item.display_id}" => {}}}, item: item).call).to be true
      end

      it 'should pass validation if mandatory field are present' do
        item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox]})
        expect(Catalog::MandatoryItemFieldValidator.new(params: params(item, %w[text1 text2 text3]), item: item).call).to be true
      end

      it 'should not pass the validation if mandatory fields not present' do
        item = create_service_item_with_custom_fields(@category.id, {label_value: [:number, :decimal, :checkbox]})
        Account.current.business_rules.where(item_id: item.id).find_each { |br| br.update!(state: BusinessRules::Constants::STATE[:inactive]) }
        allow_any_instance_of(Catalog::MandatoryItemFieldValidator).to receive(:business_rule_present?).and_return(false)
        expect(Catalog::MandatoryItemFieldValidator.new(params: params(item, %w[text1 text2]), item: item).call).to be false
      end
    end
  end
end
