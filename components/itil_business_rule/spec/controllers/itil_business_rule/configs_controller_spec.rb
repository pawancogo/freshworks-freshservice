# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ItilBusinessRule::ConfigsController, type: :controller do
  routes { ItilBusinessRule::Engine.routes }
  include(::FormFieldTestHelper)

  let(:user) { @agent }
  let(:module_type) { 'ticket' }

  def task_form_setup(module_type: 'ticket')
    @task_module_type = module_type
    task_form = form
    task_form.destroy if task_form
    task_form = Account.current.safe_send("build_#{module_type}_task_form", name: "#{module_type.capitalize} Task Form", fields: FormService::ItTaskFields.get_default_fields)
    task_form.save!
  end

  def field_class
    Itil::ItTaskFormField
  end

  def create_task_custom_fields
    delete_custom_fields
    create_custom_field(:string, column_name: 'gf_blob01')
    create_custom_field(:text, column_name: 'gf_blob15')
    create_custom_field(:bigint)
    create_custom_field(:date)
    create_custom_field(:boolean)
  end

  def form
    @account.send("#{@task_module_type}_task_form")
  end

  STANDARD_FIELD_CONFIGS = [
    [%w[title description], 'is_not', 'abc'],
    [%w[group_id owner_id], 'includes', %w[1 2]],
    [['status'], 'includes', %w[1 2 3 4]],
    [['notify_before'], 'includes', %w[0 900 1800 2700 3600 7200]],
    [%w[due_date planned_start_date planned_end_date], 'is_in_the_range', ['13 Nov, 2025', '14 Nov, 2025']]
  ].freeze

  CUSTOM_FIELD_CONFIGS = {
    [:custom_text] => %w[contains abc123],
    [:custom_paragraph] => %w[contains afdasf],
    [:custom_checkbox] => ['selected', nil],
    [:custom_number, :custom_big_number] => %w[greater_than 100],
    [:custom_dropdown] => ['includes', %w[1 2]],
    [:custom_date, :custom_datetime] => ['is_in_the_range', ['13 Nov, 2025', '14 Nov, 2025']],
    [:custom_decimal] => ['is_not', '100.0']
  }.freeze

  def build_task_rule_data_payload(module_type_param)
    task_form = form
    standard_fields = task_form.active_fields.reject(&:custom?)
    custom_fields = task_form.active_fields.select(&:custom?)

    all_field_configs = collect_all_field_configs(standard_fields, custom_fields)
    return empty_payload if all_field_configs.size < 2

    action_field_configs, condition_field_configs = split_field_configs(all_field_configs)

    {
      'action_data' => build_action_data(action_field_configs),
      'condition_data' => build_condition_data(condition_field_configs, module_type_param)
    }
  end

  private

  def collect_all_field_configs(standard_fields, custom_fields)
    configs = []
    configs.concat(collect_standard_field_configs(standard_fields))
    configs.concat(collect_custom_field_configs(custom_fields))
    configs
  end

  def collect_standard_field_configs(standard_fields)
    STANDARD_FIELD_CONFIGS.each_with_object([]) do |(field_names, operator, value), configs|
      Array(field_names).each do |field_name|
        field = standard_fields.find { |f| f.name == field_name }
        next unless field

        configs << {
          name: field_name,
          operator: operator,
          value: value,
          field_type: :standard
        }
      end
    end
  end

  def collect_custom_field_configs(custom_fields)
    CUSTOM_FIELD_CONFIGS.each_with_object([]) do |(field_types, (operator, value)), configs|
      field = custom_fields.find { |f| field_types.include?(f.field_type) }
      next unless field

      configs << {
        name: field.name,
        operator: operator,
        value: value,
        field_type: field.field_type
      }
    end
  end

  def split_field_configs(all_field_configs)
    max_action_fields = [all_field_configs.size - 1, 3].min
    num_action_fields = rand(1..max_action_fields)
    action_field_configs = all_field_configs.sample(num_action_fields)
    condition_field_configs = all_field_configs - action_field_configs
    [action_field_configs, condition_field_configs]
  end

  def build_action_data(action_field_configs)
    action_properties = %w[mandate show hide]
    actions = action_field_configs.map do |config|
      {
        'name' => [config[:name]],
        'property' => action_properties.sample
      }
    end
    { 'action' => actions }
  end

  def build_condition_data(condition_field_configs, module_type_param)
    conditions = condition_field_configs.map do |config|
      condition = {
        'name' => config[:name],
        'operator' => config[:operator],
        'evaluate_on' => "#{module_type_param}_task"
      }
      condition['value'] = config[:value] if config[:value]
      condition
    end
    { 'all' => conditions }
  end

  def empty_payload
    { 'action_data' => { 'action' => [] }, 'condition_data' => { 'all' => [] } }
  end

  before do
    setup
    allow(controller).to receive(:current_user).and_return(user)
    allow(controller).to receive(:requires_temp_feature).and_return(true)
    @account.features.business_rules.create
  end

  describe 'GET #show' do
    before(:each) do
      stub_private_api
    end

    let(:config_id) { '123' }
    let(:rule_data_payload) do
      {
        'action_data' => {
          'action' => [
            { 'name' => ['priority'], 'property' => 'mandate' },
            { 'name' => ['impact'], 'property' => 'show' },
            {
              'name' => ['category'],
              'values' => [
                {
                  'display_id' => 1,
                  'nested_options' => [
                    {
                      'display_id' => 2,
                      'nested_options' => [
                        { 'display_id' => 3, 'nested_options' => nil }
                      ]
                    }
                  ]
                }
              ],
              'property' => 'populate',
              'nested_levels' => %w[sub_category item_category]
            }
          ]
        },
        'condition_data' => {
          'all' => [
            { 'name' => 'status', 'value' => ['1'], 'operator' => 'includes', 'evaluate_on' => 'problem' },
            { 'name' => 'reporting_manager_id', 'value' => ['5'], 'operator' => 'includes', 'evaluate_on' => 'current_user' }
          ]
        }
      }
    end

    it 'returns a successful response with rendered item' do
      item = FactoryBot.build(:business_rule, rule_data: rule_data_payload)
      allow(ItilBusinessRule::ConfigShowService).to receive(:call).with(config_id: config_id, current_module: module_type).and_return({ item: item, meta_info: nil })
      get :show, controller_params({ module_type: module_type, id: config_id })
      expect(response).to have_http_status(:ok)
      expected = JSON.parse(ItilBusinessRule::ConfigBlueprint.render(item, view: :public_api_show, root: :business_rule))
      expect(JSON.parse(response.body)).to eq(expected)
    end

    it 'calls ConfigShowService with correct params' do
      allow(ItilBusinessRule::ConfigShowService).to receive(:call).and_return({ item: FactoryBot.build(:business_rule, rule_data: rule_data_payload), meta_info: nil })
      expect(ItilBusinessRule::ConfigShowService).to receive(:call).with(config_id: config_id, current_module: module_type)
      get :show, controller_params({ module_type: module_type, id: config_id })
    end

    it 'passes meta_info to render_business_rule_json' do
      item = FactoryBot.build(:business_rule, rule_data: rule_data_payload)
      meta = { total: 1 }
      allow(ItilBusinessRule::ConfigShowService).to receive(:call).and_return({ item: item, meta_info: meta })
      expect(controller).to receive(:render_business_rule_json).with(item: item, view_name: :public_api_show, meta_info: meta)
      get :show, controller_params({ module_type: module_type, id: config_id })
    end

    context 'when module_type is invalid' do
      it 'renders error response and does not call service' do
        expect(ItilBusinessRule::ConfigShowService).not_to receive(:call)
        get :show, controller_params({ module_type: 'invalid', id: config_id })
        expect(response).to have_http_status(:bad_request)
      end
    end

    it 'end-to-end returns the business rule without stubbing' do
      rule = FactoryBot.create(
        :business_rule,
        module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem],
        flags: 0,
        rule_data: rule_data_payload
      )
      get :show, controller_params({ module_type: 'problem', id: rule.id })
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['business_rule']['id']).to eq(rule.id)
    end

    context 'Task Business Rules' do
      context 'Ticket Task' do
        before(:each) do
          task_form_setup(module_type: 'ticket')
          create_task_custom_fields
        end

        let(:task_rule_data_payload) { build_task_rule_data_payload('ticket') }

        it 'returns a successful response with rendered item' do
          rule = FactoryBot.create(
            :business_rule,
            module_type: ItilBusinessRule::Constants::MODULE_TYPE[:ticket_task],
            flags: 0,
            rule_data: task_rule_data_payload
          )
          get :show, controller_params({ module_type: 'ticket_task', id: rule.id })
          expect(response).to have_http_status(:ok)
          task_br_result = ItilBusinessRule::Services::ShowBusinessRule::Task.new(config_id: rule.id, main_module: :ticket_task).config_info
          task_br_blueprint_resp = ItilBusinessRule::ConfigBlueprint.render_as_json(task_br_result[:item], { view: :public_api_show, root: :business_rule, meta: task_br_result[:meta_info][:meta] })
          expect(JSON.parse(response.body)).to eq(task_br_blueprint_resp)
        end
      end

      context 'Change Task' do
        before(:each) do
          task_form_setup(module_type: 'change')
          create_task_custom_fields
        end

        let(:task_rule_data_payload) { build_task_rule_data_payload('change') }

        it 'returns a successful response with rendered item' do
          rule = FactoryBot.create(
            :business_rule,
            module_type: ItilBusinessRule::Constants::MODULE_TYPE[:change_task],
            flags: 0,
            rule_data: task_rule_data_payload
          )
          get :show, controller_params({ module_type: 'change_task', id: rule.id })
          expect(response).to have_http_status(:ok)
          task_br_result = ItilBusinessRule::Services::ShowBusinessRule::Task.new(config_id: rule.id, main_module: :change_task).config_info
          task_br_blueprint_resp = ItilBusinessRule::ConfigBlueprint.render_as_json(task_br_result[:item], { view: :public_api_show, root: :business_rule, meta: task_br_result[:meta_info][:meta] })
          expect(JSON.parse(response.body)).to eq(task_br_blueprint_resp)
        end
      end

      context 'Problem Task' do
        before(:each) do
          task_form_setup(module_type: 'problem')
          create_task_custom_fields
        end

        let(:task_rule_data_payload) { build_task_rule_data_payload('problem') }

        it 'returns a successful response with rendered item' do
          rule = FactoryBot.create(
            :business_rule,
            module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem_task],
            flags: 0,
            rule_data: task_rule_data_payload
          )
          get :show, controller_params({ module_type: 'problem_task', id: rule.id })
          expect(response).to have_http_status(:ok)
          task_br_result = ItilBusinessRule::Services::ShowBusinessRule::Task.new(config_id: rule.id, main_module: :problem_task).config_info
          task_br_blueprint_resp = ItilBusinessRule::ConfigBlueprint.render_as_json(task_br_result[:item], { view: :public_api_show, root: :business_rule, meta: task_br_result[:meta_info][:meta] })
          expect(JSON.parse(response.body)).to eq(task_br_blueprint_resp)
        end
      end
    end
  end

  describe 'GET #index' do
    before(:each) do
      stub_private_api
    end

    it 'returns a successful response' do
      service_instance = instance_double('ItilBusinessRule::ListBusinessRulesService')
      allow(ItilBusinessRule::ListBusinessRulesService).to receive(:new).with(current_module: module_type, ws_context: false).and_return(service_instance)
      allow(service_instance).to receive(:scoper_by_position).and_return([])
      get :index, controller_params({ module_type: module_type })
      expect(response).to have_http_status(:ok)
    end

    it 'returns a JSON response with items' do
      rule_data = {'action_data': {'action': [{'name': %W(status), 'property': 'hide'}]}, 'condition_data': {'all': [{ 'name': 'priority', 'value': '1', 'operator': 'is', 'evaluate_on': 'ticket' }]}}
      items = FactoryBot.create_list(:business_rule, 2, flags: 0, rule_data: rule_data) do |biz_rule|
        biz_rule.name = Faker::Lorem.sentence(word_count: 3)
      end
      service_instance = instance_double('ItilBusinessRule::ListBusinessRulesService')
      allow(ItilBusinessRule::ListBusinessRulesService).to receive(:new).with(current_module: module_type, ws_context: false).and_return(service_instance)
      allow(service_instance).to receive(:scoper_by_position).and_return(items)
      get :index, controller_params({ module_type: module_type })
      expect(response).to have_http_status(:ok)
      expected_response = JSON.parse(ItilBusinessRule::ConfigBlueprint.render(items, view: :private_api_index, root: :business_rule))
      expect(JSON.parse(response.body)).to eq(expected_response)
    end

    it 'uses ListBusinessRulesService with correct params' do
      service_instance = instance_double('ItilBusinessRule::ListBusinessRulesService')
      expect(ItilBusinessRule::ListBusinessRulesService).to receive(:new).with(current_module: module_type, ws_context: false).and_return(service_instance)
      expect(service_instance).to receive(:scoper_by_position).and_return([])
      get :index, controller_params({ module_type: module_type })
    end

    context 'when module_type is invalid' do
      it 'renders error response' do
        get :index, controller_params({ module_type: 'invalid_module' })
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'Task Business Rules' do
      context 'Ticket Task' do
        before(:each) do
          task_form_setup(module_type: 'ticket')
          create_task_custom_fields
        end

        let(:task_rule_data_payload) { build_task_rule_data_payload('ticket') }

        it 'returns a successful response', testId: %w[61789333 61789344 61789343 61789342 61789341 61789340 61789339 61789337 61789345] do
          rule = FactoryBot.create(
            :business_rule,
            module_type: ItilBusinessRule::Constants::MODULE_TYPE[:ticket_task],
            flags: 0,
            rule_data: task_rule_data_payload
          )
          get :index, controller_params({ module_type: 'ticket_task' })
          expect(response).to have_http_status(:ok)
          expected_response = JSON.parse(ItilBusinessRule::ConfigBlueprint.render([rule], view: :private_api_index, root: :business_rule))
          expect(JSON.parse(response.body)).to eq(expected_response)
        end
      end

      context 'Change Task' do
        before(:each) do
          task_form_setup(module_type: 'change')
          create_task_custom_fields
        end

        let(:task_rule_data_payload) { build_task_rule_data_payload('change') }

        it 'returns a successful response with rendered item', testId: %w[61789336 61789335 61789334 61789332 61789338 61789356 61789355 61789354] do
          rule = FactoryBot.create(
            :business_rule,
            module_type: ItilBusinessRule::Constants::MODULE_TYPE[:change_task],
            flags: 0,
            rule_data: task_rule_data_payload
          )
          get :index, controller_params({ module_type: 'change_task' })
          expect(response).to have_http_status(:ok)
          expected_response = JSON.parse(ItilBusinessRule::ConfigBlueprint.render([rule], view: :private_api_index, root: :business_rule))
          expect(JSON.parse(response.body)).to eq(expected_response)
        end
      end

      context 'Problem Task' do
        before(:each) do
          task_form_setup(module_type: 'problem')
          create_task_custom_fields
        end

        let(:task_rule_data_payload) { build_task_rule_data_payload('problem') }

        it 'returns a successful response with rendered item', testId: %w[61789353 61789352 61789351 61789350 61789349 61789348 61789347 61789346] do
          rule = FactoryBot.create(
            :business_rule,
            module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem_task],
            flags: 0,
            rule_data: task_rule_data_payload
          )
          get :index, controller_params({ module_type: 'problem_task' })
          expect(response).to have_http_status(:ok)
          expected_response = JSON.parse(ItilBusinessRule::ConfigBlueprint.render([rule], view: :private_api_index, root: :business_rule))
          expect(JSON.parse(response.body)).to eq(expected_response)
        end
      end
    end
  end

  describe 'GET #filter_component_source_data' do
    before(:each) do
      stub_private_api
    end

    let(:filter_modules) { %w(problem current_user current_entity system) }
    let(:filter_params) do
      { module_type: 'problem', modules: filter_modules, include: 'current_user_req_groups' }
    end

    it 'returns a successful response' do
      get :filter_component_source_data, controller_params(filter_params)
      expect(response).to have_http_status(:ok)
    end

    it 'calls FilterComponentService with correct params' do
      expect(Shared::Services::FilterComponentService).to receive(:call).with(modules: filter_modules, main_module: 'problem').and_return([])
      get :filter_component_source_data, controller_params(filter_params)
      expect(response).to have_http_status(:ok)
    end

    context 'when module_type is invalid' do
      it 'renders error response' do
        get :filter_component_source_data, controller_params({ module_type: 'invalid', modules: filter_modules })
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'Task Business Rules' do
      context 'Ticket Task' do
        before(:each) do
          task_form_setup(module_type: 'ticket')
          create_task_custom_fields
        end

        let(:filter_modules) { %w(ticket_task current_user current_entity system) }
        let(:filter_params) do
          { module_type: 'ticket_task', modules: filter_modules, include: 'current_user_req_groups' }
        end

        it 'returns a successful response', testId: %w[61789181 61789182 61789177 61789211 61789212 61789213 61789214 61789215 61789216 61789217 61789218 61789219 61789220 61789221 61789222 61789223 61789210 61789209 61789208 61789207 61789206 61789205 61789204 61789203 61789202 61789201 61789200] do
          get :filter_component_source_data, controller_params(filter_params)
          expect(response).to have_http_status(:ok)
          expected_result = []
          expected_result << Task::Services::ConditionFilters::TicketTask.new.conditions_data
          expected_result << Users::Services::ConditionFilters::CurrentUser.new.conditions_data
          expected_result << Task::Services::ConditionFilters::CurrentTicketTask.new.conditions_data
          expected_result << Shared::Services::ConditionFilters::System.new.conditions_data
          expect(JSON.parse(response.body)).to eq(JSON.parse(expected_result.to_json))
        end
      end

      context 'Change Task' do
        before(:each) do
          task_form_setup(module_type: 'change')
          create_task_custom_fields
        end

        let(:filter_modules) { %w(change_task current_user current_entity system) }
        let(:filter_params) do
          { module_type: 'change_task', modules: filter_modules, include: 'current_user_req_groups' }
        end

        it 'returns a successful response', testId: %w[61789230 61789229 61789228 61789227 61789226 61789235 61789257 61789258 61789259 61789260 61789261 61789251 61789262 61789263 61789264 61789265 61789266 61789267 61789255 61789245 61789246 61789247 61789272 61789273 61789274 61789275 61789276] do
          get :filter_component_source_data, controller_params(filter_params)
          expect(response).to have_http_status(:ok)
          expected_result = []
          expected_result << Task::Services::ConditionFilters::ChangeTask.new.conditions_data
          expected_result << Users::Services::ConditionFilters::CurrentUser.new.conditions_data
          expected_result << Task::Services::ConditionFilters::CurrentChangeTask.new.conditions_data
          expected_result << Shared::Services::ConditionFilters::System.new.conditions_data
          expect(JSON.parse(response.body)).to eq(JSON.parse(expected_result.to_json))
        end
      end

      context 'Problem Task' do
        before(:each) do
          task_form_setup(module_type: 'problem')
          create_task_custom_fields
        end

        let(:filter_modules) { %w(problem_task current_user current_entity system) }
        let(:filter_params) do
          { module_type: 'problem_task', modules: filter_modules, include: 'current_user_req_groups' }
        end

        it 'returns a successful response', testId: %w[61789304 61789292 61789293 61789294 61789295 61789296 61789297 61789298 61789299 61789300 61789301 61789302 61789331 61789330 61789329 61789328 61789327 61789326 61789325 61789324 61789323 61789322 61789321 61789320 61789319 61789318 61789303] do
          get :filter_component_source_data, controller_params(filter_params)
          expect(response).to have_http_status(:ok)
          expected_result = []
          expected_result << Task::Services::ConditionFilters::ProblemTask.new.conditions_data
          expected_result << Users::Services::ConditionFilters::CurrentUser.new.conditions_data
          expected_result << Task::Services::ConditionFilters::CurrentProblemTask.new.conditions_data
          expected_result << Shared::Services::ConditionFilters::System.new.conditions_data
          expect(JSON.parse(response.body)).to eq(JSON.parse(expected_result.to_json))
        end
      end
    end
  end

  describe 'POST #create' do
    before(:each) do
      stub_private_api
    end

    let(:base_condition_data) do
      {
        all: [
          { name: 'status', operator: 'includes', value: ['1'], evaluate_on: 'problem' },
          { name: 'priority', operator: 'includes', value: ['2'], evaluate_on: 'problem' }
        ]
      }
    end

    let(:base_action_data) do
      {
        action: [
          { name: ['impact'], property: 'show' },
          { name: ['group_id'], property: 'mandate' }
        ]
      }
    end

    let(:common_payload) do
      {
        name: 'TestProblemBizRule2',
        description: '',
        module_type: 'problem',
        user_type: 'agent',
        form_type: 'new_form',
        is_reversible: true,
        is_validation: false,
        condition_data: base_condition_data,
        action_data: base_action_data,
        state: 'inactive',
        rule_type: 'client_side'
      }
    end

    let(:rule_data) do
      { 'condition_data' => base_condition_data.deep_stringify_keys, 'action_data' => base_action_data.deep_stringify_keys }
    end

    context 'success case' do
      it 'calls service with expected params and returns 200' do
        item = FactoryBot.build(:business_rule, flags: 0, rule_data: rule_data)
        allow(ItilBusinessRule::ConfigsSaveService).to receive(:call).and_return({ success: true, item: item })
        post :create, controller_params({ module_type: 'problem', config: common_payload }, false)
        expect(response).to have_http_status(:ok)
      end

      it 'creates a business rule and returns 200' do
        biz_rule_name = "TestBusinessRule-#{SecureRandom.hex(4)}"
        post :create, controller_params({ module_type: 'problem', config: common_payload.merge(name: biz_rule_name) }, false)
        expect(response).to have_http_status(:ok)
        biz_rule = Account.current.business_rules.find_by(name: biz_rule_name)
        expect(biz_rule).to be_present
      end
    end

    context 'failure cases' do
      it 'renders errors when service returns failure' do
        failed_item = BusinessRule.new
        allow(failed_item).to receive(:errors).and_return(ActiveModel::Errors.new(failed_item).tap { |e| e.add(:base, :invalid) })
        allow(failed_item).to receive(:error_options).and_return({})
        allow(ItilBusinessRule::ConfigsSaveService).to receive(:call).and_return({ success: false, item: failed_item })

        payload = common_payload.merge(form_type: 'new_form', state: 'inactive', rule_type: 'client_side')
        post :create, controller_params({ module_type: 'problem', config: payload }, false)

        expect(response).to have_http_status(:bad_request)
      end

      it 'renders error response for invalid module_type' do
        payload = common_payload.merge(form_type: 'new_form', state: 'inactive', rule_type: 'client_side')
        expect(ItilBusinessRule::ConfigsSaveService).not_to receive(:call)
        post :create, controller_params({ module_type: 'invalid', config: payload }, false)
        expect(response).to have_http_status(:bad_request)
      end
    end

    context 'Task Business Rules' do
      let(:base_condition_data) { task_rule_data['condition_data'].deep_symbolize_keys }
      let(:base_action_data) { task_rule_data['action_data'].deep_symbolize_keys }

      let(:common_payload) do
        {
          name: 'TestTicketTaskBizRule',
          description: '',
          module_type: 'ticket_task',
          user_type: 'agent',
          form_type: 'new_form',
          is_reversible: true,
          is_validation: false,
          condition_data: base_condition_data,
          action_data: base_action_data,
          state: 'inactive',
          rule_type: 'client_side'
        }
      end

      context 'Ticket Task' do
        before(:each) do
          task_form_setup(module_type: 'ticket')
          create_task_custom_fields
        end

        let(:task_rule_data) { build_task_rule_data_payload('ticket') }

        it 'creates a business rule and returns 200', testId: %w[61789170 61789171 61789197 61789196 61789195 61789194 61789193 61789192 61789191 61789190 61789189 61789188 61789187 61789186 61789185 61789183 61789184 61789172 61789173 61789174 61789175 61789176 61789178 61789179 61789180 61789199 61789198] do
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
          allow(Workspace).to receive(:single_workspace_mode).and_return(false)
          allow(Workspace).to receive(:current).and_return(Workspace.global_workspace)
          biz_rule_name = "TestTicketTaskRule-#{SecureRandom.hex(4)}"
          post :create, controller_params({ module_type: 'ticket_task', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config: common_payload.merge(name: biz_rule_name, module_type: 'ticket_task') }, false)
          expect(response).to have_http_status(:ok)
          biz_rule = Account.current.business_rules.find_by(name: biz_rule_name)
          expect(biz_rule).to be_present
          task_br_blueprint_resp = ItilBusinessRule::ConfigBlueprint.render_as_json(biz_rule, { view: :public_api_show, root: :business_rule })
          expect(JSON.parse(response.body)).to eq(task_br_blueprint_resp)
        end

        it 'Should not allow creating task business rule in local workspace' do
          allow(Workspace).to receive(:multi_workspace_mode?).and_return(true)
          allow(Workspace).to receive(:single_workspace_mode).and_return(false)
          allow(Workspace).to receive(:current).and_return(Workspace.primary_workspace)
          biz_rule_name = "TestTicketTaskRule-#{SecureRandom.hex(4)}"
          post :create, controller_params({ module_type: 'ticket_task', workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, config: common_payload.merge(name: biz_rule_name, module_type: 'ticket_task') }, false)
          expect(response).to have_http_status(:bad_request)
          err_resp = JSON.parse(response.body)
          expect(err_resp['description']).to eq('Validation failed')
          expect(err_resp['errors'][0]['message']).to eq(I18n.t('cmdb.import.errors.invalid_workspace'))
        end
      end

      context 'Change Task' do
        before(:each) do
          task_form_setup(module_type: 'change')
          create_task_custom_fields
        end

        let(:task_rule_data) { build_task_rule_data_payload('change') }

        it 'creates a business rule and returns 200', testId: %w[61789225 61789224 61789244 61789243 61789242 61789241 61789240 61789239 61789238 61789237 61789236 61789234 61789233 61789232 61789231 61789248 61789249 61789250 61789252 61789253 61789254 61789256 61789268 61789269 61789270 61789271 61789277] do
          allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.global_workspace)
          biz_rule_name = "TestChangeTaskRule-#{SecureRandom.hex(4)}"
          post :create, controller_params({ module_type: 'change_task', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config: common_payload.merge(name: biz_rule_name, module_type: 'change_task') }, false)
          expect(response).to have_http_status(:ok)
          biz_rule = Account.current.business_rules.find_by(name: biz_rule_name)
          expect(biz_rule).to be_present
          task_br_blueprint_resp = ItilBusinessRule::ConfigBlueprint.render_as_json(biz_rule, { view: :public_api_show, root: :business_rule })
          expect(JSON.parse(response.body)).to eq(task_br_blueprint_resp)
        end
      end

      context 'Problem Task' do
        before(:each) do
          task_form_setup(module_type: 'problem')
          create_task_custom_fields
        end

        let(:task_rule_data) { build_task_rule_data_payload('problem') }

        it 'creates a business rule and returns 200', testId: %w[61789279 61789278 61789280 61789281 61789282 61789283 61789289 61789291 61789290 61789288 61789287 61789286 61789285 61789284 61789305 61789306 61789307 61789308 61789309 61789310 61789311 61789312 61789313 61789314 61789315 61789316 61789317] do
          allow_any_instance_of(Workspace).to receive(:current).and_return(Workspace.global_workspace)
          biz_rule_name = "TestProblemTaskRule-#{SecureRandom.hex(4)}"
          post :create, controller_params({ module_type: 'problem_task', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, config: common_payload.merge(name: biz_rule_name, module_type: 'problem_task') }, false)
          expect(response).to have_http_status(:ok)
          biz_rule = Account.current.business_rules.find_by(name: biz_rule_name)
          expect(biz_rule).to be_present
          task_br_blueprint_resp = ItilBusinessRule::ConfigBlueprint.render_as_json(biz_rule, { view: :public_api_show, root: :business_rule })
          expect(JSON.parse(response.body)).to eq(task_br_blueprint_resp)
        end
      end
    end
  end

  describe 'PUT #update' do
    before(:each) do
      stub_private_api
    end

    let(:config_id) { '321' }

    let(:update_payload) do
      {
        name: 'Updated Name',
        description: 'Updated',
        module_type: 'problem',
        user_type: 'agent',
        form_type: 'edit_form',
        is_reversible: false,
        is_validation: true,
        condition_data: { all: [] },
        action_data: { action: [] },
        state: 'active',
        rule_type: 'server_side'
      }
    end

    let(:rule_data) do
      { 'condition_data' => update_payload[:condition_data].deep_stringify_keys, 'action_data' => update_payload[:action_data].deep_stringify_keys }
    end

    context 'success case' do
      it 'calls service with expected params and returns 200', testId: %w[61789409 61789410 61789411 61789408 61789419] do
        item = FactoryBot.build(:business_rule, flags: 0, rule_data: rule_data)
        expect(ItilBusinessRule::ConfigsSaveService).to receive(:call) do |args|
          expect(args[:config_id]).to eq(config_id)
          expect(args[:action]).to eq(:update)
          expect(args[:params].to_unsafe_h.deep_symbolize_keys).to eq(update_payload)
          { success: true, item: item }
        end
        put :update, controller_params({ module_type: 'problem', id: config_id, config: update_payload }, false)
        expect(response).to have_http_status(:ok)
      end

      it 'end-to-end updates a business rule without stubbing', testId: %w[61789424 61789423 61789422 61789421 61789420 61789418] do
        rule = FactoryBot.create(
          :business_rule,
          module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem],
          flags: 0,
          name: 'Old Name',
          rule_data: rule_data
        )
        new_name = "Updated-#{SecureRandom.hex(4)}"
        e2e_payload = update_payload.merge(name: new_name)
        put :update, controller_params({ module_type: 'problem', id: rule.id, config: e2e_payload }, false)
        expect(response).to have_http_status(:ok)
        updated = Account.current.business_rules.find(rule.id)
        expect(updated.name).to eq(new_name)
      end
    end

    context 'failure cases' do
      it 'renders errors when service returns failure', testId: %w[61789417 61789416 61789415 61789414 61789413] do
        failed_item = BusinessRule.new
        allow(failed_item).to receive(:errors).and_return(ActiveModel::Errors.new(failed_item).tap { |e| e.add(:base, :invalid) })
        allow(failed_item).to receive(:error_options).and_return({})
        allow(ItilBusinessRule::ConfigsSaveService).to receive(:call).and_return({ success: false, item: failed_item })

        put :update, controller_params({ module_type: 'problem', id: config_id, config: update_payload }, false)
        expect(response).to have_http_status(:bad_request)
      end

      it 'renders error response for invalid module_type and does not call service', testId: %w[61789412 61789425 61789426 61789427 61789428 61789429] do
        expect(ItilBusinessRule::ConfigsSaveService).not_to receive(:call)
        put :update, controller_params({ module_type: 'invalid', id: config_id, config: update_payload }, false)
        expect(response).to have_http_status(:bad_request)
      end
    end
  end

  describe 'PUT #update_state' do
    before(:each) do
      stub_private_api
    end

    let(:config_id) { '777' }

    let(:rule_data_payload) do
      {
        'action_data' => {
          'action' => [
            { 'name' => ['priority'], 'property' => 'mandate' },
            { 'name' => ['impact'], 'property' => 'show' },
            {
              'name' => ['category'],
              'values' => [
                {
                  'display_id' => 1,
                  'nested_options' => [
                    {
                      'display_id' => 2,
                      'nested_options' => [
                        { 'display_id' => 3, 'nested_options' => nil }
                      ]
                    }
                  ]
                }
              ],
              'property' => 'populate',
              'nested_levels' => %w[sub_category item_category]
            }
          ]
        },
        'condition_data' => {
          'all' => [
            { 'name' => 'status', 'value' => ['1'], 'operator' => 'includes', 'evaluate_on' => 'problem' },
            { 'name' => 'reporting_manager_id', 'value' => ['5'], 'operator' => 'includes', 'evaluate_on' => 'current_user' }
          ]
        }
      }
    end

    it 'calls service to toggle state and returns 200', testId: %w[61789378 61789381] do
      item = FactoryBot.build(:business_rule, flags: 0, rule_data: { 'condition_data' => { 'all' => [] }, 'action_data' => { 'action' => [] } })
      expect(ItilBusinessRule::ConfigsSaveService).to receive(:call).with(config_id: config_id, params: kind_of(ActionController::Parameters), action: :toggle_state).and_return({ success: true, item: item })
      put :update_state, controller_params({ module_type: 'problem', id: config_id })
      expect(response).to have_http_status(:ok)
    end

    it 'end-to-end toggles the state without stubbing', testId: %w[61789388 61789389] do
      rule = FactoryBot.create(:business_rule, module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem], flags: 0, rule_data: rule_data_payload)
      put :update_state, controller_params({ module_type: 'problem', id: rule.id })
      expect(response).to have_http_status(:ok)
      updated = Account.current.business_rules.find(rule.id)
      expect(updated.state).not_to be_nil
    end
  end

  describe 'POST #reorder' do
    before(:each) do
      stub_private_api
    end

    it 'calls reorder service and returns success', testId: %w[61789435 61789432] do
      expect(ItilBusinessRule::ReorderBusinessRulesService).to receive(:new) do |args|
        np = args[:new_positions]
        np = np.to_unsafe_h if np.respond_to?(:to_unsafe_h)
        expect(args[:current_module]).to eq('problem')
        expect(np).to eq({ '3247802' => 2, '3247805' => 1 })
        instance_double('ReorderService', call: nil)
      end
      post :reorder, controller_params({ module_type: 'problem', reorderlist: { '3247802' => 2, '3247805' => 1 } }, false)
      expect(response).to have_http_status(:ok)
      body = JSON.parse(response.body)
      expect(body['success']).to eq(true)
      expect(body['message']).to eq('update_success')
    end

    it 'end-to-end reorders business rules without stubbing', testId: %w[61789433 61789434] do
      r1 = FactoryBot.create(:business_rule, module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem], flags: 0, position: 1)
      r2 = FactoryBot.create(:business_rule, module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem], flags: 0, position: 2)
      payload = { r1.id.to_s => 2, r2.id.to_s => 1 }
      post :reorder, controller_params({ module_type: 'problem', reorderlist: payload }, false)
      expect(response).to have_http_status(:ok)
      r1.reload; r2.reload
      expect(r1.position).not_to eq(r2.position)
      expect(r1.position).to be > 0
      expect(r2.position).to be > 0
    end
  end

  describe 'DELETE #destroy' do
    before(:each) do
      stub_private_api
    end

    it 'destroys the business rule and returns 204', testId: %w[61789392 61789394] do
      rule = FactoryBot.create(:business_rule, module_type: ItilBusinessRule::Constants::MODULE_TYPE[:problem], flags: 0)
      delete :destroy, controller_params({ module_type: 'problem', id: rule.id })
      expect(response).to have_http_status(:no_content)
      expect(Account.current.business_rules.find_by(id: rule.id)).to be_nil
    end
  end

  describe 'GET #executor_configs' do
    before(:each) do
      stub_private_api
      # Stub privilege checking to return true by default
      allow(Users::Acl::PublicInterface).to receive(:privilege?).and_return(true)
      # Create a valid filter validation object instead of stubbing the method
      valid_filter = double('FilterValidation', valid?: true, errors: [], error_options: {})
      allow(FilterValidation).to receive(:new).and_return(valid_filter)
    end

    let(:executor_params) do
      {
        module_type: 'problem',
        user_type: 'agent',
        form_type: 'edit_form',
        module_id: '123'
      }
    end

    let(:success_response) do
      {
        success: true,
        item: {
          business_rules: [
            {
              id: 1,
              name: 'Test Rule',
              condition_data: { all: [] },
              action_data: { action: [] }
            }
          ]
        }
      }
    end

    let(:validation_error) do
      # Create a proper validation object with ActiveModel::Errors
      validation_object = Class.new do
        include ActiveModel::Validations
        attr_accessor :error_options

        def initialize
          @error_options = {}
        end
      end.new
      validation_object.errors.add(:base, 'Invalid params')
      validation_object
    end

    let(:failure_response) do
      {
        success: false,
        item: validation_error
      }
    end

    context 'successful response' do
      before do
        allow(ItilBusinessRule::ExecutorConfigsService).to receive(:call).and_return(success_response)
      end

      it 'returns a successful response' do
        get :executor_configs, controller_params(executor_params)
        expect(response).to have_http_status(:ok)
      end

      it 'calls ExecutorConfigsService with correct params' do
        expect(ItilBusinessRule::ExecutorConfigsService).to receive(:call)
        .with(params: kind_of(ActionController::Parameters), action: :executor_configs)
        .and_return(success_response)

        get :executor_configs, controller_params(executor_params)
      end

      it 'renders executor_configs view with no root name' do
        expect(controller).to receive(:render_br_response)
        .with(success_response, root_name: nil, view_name: :executor_configs)

        get :executor_configs, controller_params(executor_params)
      end

      it 'passes all required parameters to service' do
        expect(ItilBusinessRule::ExecutorConfigsService).to receive(:call) do |args|
          params = args[:params]
          expect(params[:module_type]).to eq('problem')
          expect(params[:user_type]).to eq('agent')
          expect(params[:form_type]).to eq('edit_form')
          expect(params[:module_id]).to eq('123')
          expect(args[:action]).to eq(:executor_configs)
          success_response
        end

        get :executor_configs, controller_params(executor_params)
      end
    end

    context 'validation failure' do
      before do
        allow(ItilBusinessRule::ExecutorConfigsService).to receive(:call).and_return(failure_response)
      end

      it 'renders custom errors when service returns failure' do
        expect(controller).to receive(:render_custom_errors).with(failure_response[:item], true)
        get :executor_configs, controller_params(executor_params)
      end

      it 'still calls the service even with invalid data' do
        expect(ItilBusinessRule::ExecutorConfigsService).to receive(:call)
        .with(params: kind_of(ActionController::Parameters), action: :executor_configs)
        .and_return(failure_response)

        get :executor_configs, controller_params(executor_params)
      end
    end

    context 'parameter validation' do
      it 'validates required filter params' do
        # The controller validates params in validate_filter_params method
        expect(controller).to receive(:validate_filter_params)
        allow(ItilBusinessRule::ExecutorConfigsService).to receive(:call).and_return(success_response)

        get :executor_configs, controller_params(executor_params)
      end

      context 'when module_type is invalid' do
        it 'renders error response and does not call service' do
          # Override the FilterValidation stub for this specific test
          allow(FilterValidation).to receive(:new).and_call_original
          expect(ItilBusinessRule::ExecutorConfigsService).not_to receive(:call)
          get :executor_configs, controller_params(executor_params.merge(module_type: 'invalid'))
          expect(response).to have_http_status(:bad_request)
        end
      end

      context 'when required params are missing' do
        it 'handles missing user_type' do
          params_without_user_type = executor_params.except(:user_type)
          allow(ItilBusinessRule::ExecutorConfigsService).to receive(:call).and_return(failure_response)

          get :executor_configs, controller_params(params_without_user_type)
          # Should still reach the service, which will handle the validation
          expect(ItilBusinessRule::ExecutorConfigsService).to have_received(:call)
        end

        it 'handles missing form_type' do
          params_without_form_type = executor_params.except(:form_type)
          allow(ItilBusinessRule::ExecutorConfigsService).to receive(:call).and_return(failure_response)

          get :executor_configs, controller_params(params_without_form_type)
          expect(ItilBusinessRule::ExecutorConfigsService).to have_received(:call)
        end
      end
    end

    context 'with different parameter combinations' do
      before do
        allow(ItilBusinessRule::ExecutorConfigsService).to receive(:call).and_return(success_response)
      end

      it 'handles new_form type' do
        params_with_new_form = executor_params.merge(form_type: 'new_form')
        get :executor_configs, controller_params(params_with_new_form)

        expect(ItilBusinessRule::ExecutorConfigsService).to have_received(:call) do |args|
          expect(args[:params][:form_type]).to eq('new_form')
        end
      end

      it 'handles requester user_type' do
        params_with_requester = executor_params.merge(user_type: 'requester')
        get :executor_configs, controller_params(params_with_requester)

        expect(ItilBusinessRule::ExecutorConfigsService).to have_received(:call) do |args|
          expect(args[:params][:user_type]).to eq('requester')
        end
      end

      it 'handles optional module_id' do
        params_without_module_id = executor_params.except(:module_id)
        get :executor_configs, controller_params(params_without_module_id)

        expect(ItilBusinessRule::ExecutorConfigsService).to have_received(:call) do |args|
          # When module_id is not provided, it should be nil or empty string
          expect(args[:params]['module_id']).to be_blank
        end
      end
    end

    context 'end-to-end functionality' do
      before do
        # Stub the validate_filter_params to avoid parameter validation issues in end-to-end test
        allow(controller).to receive(:validate_filter_params)
      end

      let(:rule_data) do
        {
          'condition_data' => { 'all' => [{ 'name' => 'priority', 'value' => ['High'] }] },
          'action_data' => { 'action' => [{ 'property' => 'status', 'name' => ['Open'] }] }
        }
      end
    end

    context 'error handling' do
      context 'when service raises an exception' do
        before do
          allow(ItilBusinessRule::ExecutorConfigsService).to receive(:call)
          .and_raise(StandardError, 'Service error')
        end

        it 'allows the exception to propagate' do
          expect do
            get :executor_configs, controller_params(executor_params)
          end.to raise_error(StandardError, 'Service error')
        end
      end
    end
  end
end
