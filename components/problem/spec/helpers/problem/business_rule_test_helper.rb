# frozen_string_literal: true
module Problem
  module BusinessRuleTestHelper
    def create_problem_business_rule_with_default_fields(options = {})
      ensure_business_rules_enabled
      business_rule = build_business_rule(options)
      business_rule.save! if business_rule.valid?
      business_rule
    end

    def ensure_business_rules_enabled
      Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    end

    def build_business_rule(options)
      business_rule = Account.current.business_rules.new
      set_business_rule_attributes(business_rule, options)
      business_rule
    end

    def set_business_rule_attributes(business_rule, options)
      set_basic_br_attributes(business_rule, options)
      set_advanced_br_attributes(business_rule, options)
    end

    def set_basic_br_attributes(business_rule, options)
      business_rule.name = options[:name] || 'Problem Business Rule - All Default Fields'
      business_rule.description = options[:description] || 'Tests business rule with all problem default fields'
      business_rule.module_type = BusinessRules::Constants::MODULE_TYPE[:problem]
      business_rule.user_type = options[:user_type] || BusinessRules::Constants::USER_TYPE[:agent]
      business_rule.form_type = options[:form_type] || BusinessRules::Constants::FORM_TYPE[:both]
      business_rule.item_id = options[:item_id]
    end

    def set_advanced_br_attributes(business_rule, options)
      business_rule.state = options[:state] || BusinessRules::Constants::STATE[:active]
      business_rule.flags = options[:flags] || 1
      business_rule.rule_type = options[:rule_type] || BusinessRules::Constants::RULE_TYPE[:both]
      business_rule.position = Account.current.business_rules.maximum(:position).to_i + 1
      business_rule.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      business_rule.rule_data = options[:rule_data] || default_problem_business_rule_data
    end

    def default_problem_business_rule_data
      { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['priority'], property: 'mandate' }] } }
    end

    def complex_problem_business_rule_data
      { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }, { name: 'priority', operator: 'is', value: '2', evaluate_on: 'problem' }, { name: 'impact', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['group_id'], property: 'mandate' }, { name: ['owner_id'], property: 'mandate' }, { name: ['department_id'], property: 'mandate' }] } }
    end

    def validation_problem_business_rule_data
      { condition_data: { all: [{ name: 'status', operator: 'is', value: '3', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }, { name: ['problem_cause'], property: 'mandate' }] } }
    end

    def problem_params_with_all_default_fields(options = {})
      dependencies = build_problem_dependencies(options)
      params = build_core_problem_params(options, dependencies)
      add_optional_fields(params, options)
      params
    end

    def build_problem_dependencies(options)
      {
        group: options[:group] || create_group_with_agents(@account, agent_list: [@agent.id]),
        department: options[:department] || create_department,
        requester: options[:requester] || add_new_user(@account)
      }
    end

    def build_core_problem_params(options, dependencies)
      build_basic_fields(options)
      .merge(build_assignment_fields(options, dependencies))
      .merge(build_date_params(options))
      .merge(build_workspace_param(options))
    end

    def build_basic_fields(options)
      {
        subject: options[:subject] || "Test Problem - All Default Fields #{Time.zone.now.to_i}",
        description: options[:description] || Faker::Lorem.paragraph,
        status: options[:status] || 1,
        priority: options[:priority] || 1,
        impact: options[:impact] || 1,
        email: options[:email] || Faker::Internet.email
      }
    end

    def build_assignment_fields(options, dependencies)
      {
        requester_id: options[:requester_id] || dependencies[:requester].id,
        group_id: options[:group_id] || dependencies[:group].id,
        agent_id: options[:agent_id] || @agent.id,
        department_id: options[:department_id] || dependencies[:department].id
      }
    end

    def build_date_params(options)
      {
        due_by: options[:due_by] || (DateTime.now + 2.days).utc.iso8601,
        planned_start_date: options[:planned_start_date] || (DateTime.now + 1.day).utc.iso8601,
        planned_end_date: options[:planned_end_date] || (DateTime.now + 3.days).utc.iso8601
      }
    end

    def build_workspace_param(options)
      {
        workspace_id: options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      }
    end

    def add_optional_fields(params, options)
      add_category_fields(params, options)
      params[:workaround] = options[:workaround] if options[:workaround]
      params[:custom_fields] = {} unless options.key?(:custom_fields)
    end

    def add_category_fields(params, options)
      params[:category] = options[:category] if options.key?(:category)
      params[:sub_category] = options[:sub_category] if options.key?(:sub_category)
      params[:item_category] = options[:item_category] if options.key?(:item_category)
    end

    def problem_params_with_br_validation(options = {})
      params = problem_params_with_all_default_fields(options)
      params[:br_validation_excludes] = options[:br_validation_excludes] || []
      params
    end

    def assert_business_rule_execution(problem, expected_values = {})
      expect(problem).to be_present
      expect(problem.persisted?).to be_truthy
      expected_values.each do |field, value|
        case field
        when :subject, :description then expect(problem.send(field)).to eq(value)
        when :status, :priority, :impact then expect(problem.send(field)).to eq(value)
        when :group_id, :department_id, :owner_id then expect(problem.send(field)).to eq(value)
        when :category, :sub_category, :item_category then expect(problem.send(field)).to eq(value)
        end
      end
    end

    def assert_business_rule_errors(response, expected_error_fields = [])
      expect(response.status).to eq(400)
      response_hash = JSON.parse(response.body)
      expect(response_hash).to have_key('errors')
      expected_error_fields.each { |field| expect(response_hash['errors']).to have_key(field.to_s) }
    end

    def cleanup_business_rules
      Account.current.business_rules.where(module_type: BusinessRules::Constants::MODULE_TYPE[:problem]).destroy_all
    end

    def create_multiple_problem_business_rules
      rules = []
      rules << create_problem_business_rule_with_default_fields(name: 'Status Based Rule', rule_data: default_problem_business_rule_data)
      rules << create_problem_business_rule_with_default_fields(name: 'Complex Condition Rule', rule_data: complex_problem_business_rule_data)
      rules
    end

    def assert_problem_response_with_br(response, problem, api_type: :public)
      response_hash = JSON.parse(response.body)
      expect(response.status).to eq(201)
      problem.reload
      expected = build_expected_response(problem, api_type)
      assert_attachments_match(response_hash, expected)
      expect(response_hash).to match_json_expression(expected)
    end

    def build_expected_response(problem, api_type)
      view = (api_type == :private) ? :private_api_show : :public_api_show
      blueprint_options = { view: view, root: :problem, unescape_html: true }
      ::Problem::ProblemBlueprint.render_as_json(problem, blueprint_options)
    end

    def assert_attachments_match(response_hash, expected)
      return if response_hash['problem']['attachments'].blank?

      actual_attachments = extract_attachments(response_hash)
      expected_attachments = extract_attachments(expected)
      validate_attachment_counts(actual_attachments, expected_attachments)
      validate_attachment_details(actual_attachments, expected_attachments)
    end

    def extract_attachments(response_hash)
      response_hash['problem'].delete('attachments')
    end

    def validate_attachment_counts(actual_attachments, expected_attachments)
      expect(actual_attachments.count).to eq(expected_attachments.count)
    end

    def validate_attachment_details(actual_attachments, expected_attachments)
      actual_attachments.zip(expected_attachments).each do |actual, expected_attachment|
        expect(actual['id']).to eq(expected_attachment['id'])
        expect(actual['name']).to eq(expected_attachment['name'])
        expect(actual['size']).to eq(expected_attachment['size'])
      end
    end

    def create_problem_with_business_rules(params, api_type: :public)
      post :create, construct_params({ type: 'PROBLEM' }, params)
      if response.status == 201
        response_hash = JSON.parse(response.body)
        problem = @account.problems.find_by(display_id: response_hash['problem']['id'])
        return problem
      end
      nil
    end

    def create_all_problem_custom_fields(workspace_id = nil)
      ws_id = workspace_id || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      fields = {}
      fields[:custom_text] = create_custom_field('problem', { field_type: 'custom_text', workspace_id: ws_id })
      fields[:custom_paragraph] = create_custom_field('problem', { field_type: 'custom_paragraph', workspace_id: ws_id })
      fields[:custom_checkbox] = create_custom_field('problem', { field_type: 'custom_checkbox', workspace_id: ws_id })
      fields[:custom_number] = create_custom_field('problem', { field_type: 'custom_number', workspace_id: ws_id })
      fields[:custom_dropdown] = create_custom_field('problem', { field_type: 'custom_dropdown', workspace_id: ws_id })
      fields[:custom_date] = create_custom_field('problem', { field_type: 'custom_date', workspace_id: ws_id })
      fields[:custom_decimal] = create_custom_field('problem', { field_type: 'custom_decimal', workspace_id: ws_id })
      fields[:nested_field] = create_custom_field('problem', { field_type: 'nested_field', workspace_id: ws_id })
      clear_problem_custom_field_caches
      fields
    end

    def clear_problem_custom_field_caches
      clear_account_fields
      workspace = find_workspace
      clear_workspace_fields(workspace) if workspace
      clear_memcache(workspace)
      reload_fields(workspace)
    end

    def clear_account_fields
      @account.clear_problem_fields_from_cache
      @account.reload
    end

    def find_workspace
      Workspace.current || Workspace.find_by(display_id: Workspace.primary_workspace_display_id)
    end

    def clear_workspace_fields(workspace)
      workspace.make_current
      workspace.clear_problem_fields_from_cache
      workspace.problem_fields.reload
      Cache::Memcache::Workspace.clear_field_caches(account_id: @account.id, entity: 'Itil::ProblemField', workspace_id: workspace.display_id)
    end

    def clear_memcache(workspace)
      workspace_id = workspace&.display_id || Workspace.primary_workspace_display_id
      key = MemcacheKeys.multi_key(:all_problem_fields, @account.id, workspace_id)
      MemcacheKeys.delete_from_cache(key)
    end

    def reload_fields(workspace)
      @account.problem_fields.reload
      @account.all_problem_fields_from_cache.compact! if @account.respond_to?(:all_problem_fields_from_cache)
      workspace.all_problem_fields_from_cache.compact! if workspace&.respond_to?(:all_problem_fields_from_cache)
    end

    def generate_custom_field_values(custom_fields)
      custom_field_data = {}
      field_handlers = {
        custom_text: :add_text_field_value,
        custom_paragraph: :add_paragraph_field_value,
        custom_checkbox: :add_checkbox_field_value,
        custom_number: :add_number_field_value,
        custom_dropdown: :add_dropdown_field_value,
        custom_date: :add_date_field_value,
        custom_decimal: :add_decimal_field_value,
        nested_field: :add_nested_field_values
      }

      field_handlers.each do |field_key, handler_method|
        send(handler_method, custom_field_data, custom_fields[field_key]) if custom_fields[field_key]
      end

      custom_field_data
    end

    def field_name_without_account_suffix(field)
      field.name.split('_')[0...-1].join('_')
    end

    def extract_api_name_value(api_name)
      api_name.split('::').last
    end

    def add_text_field_value(data_hash, field)
      data_hash[field_name_without_account_suffix(field)] = Faker::Lorem.sentence
    end

    def add_paragraph_field_value(data_hash, field)
      data_hash[field_name_without_account_suffix(field)] = Faker::Lorem.paragraph
    end

    def add_checkbox_field_value(data_hash, field)
      data_hash[field_name_without_account_suffix(field)] = true
    end

    def add_number_field_value(data_hash, field)
      data_hash[field_name_without_account_suffix(field)] = rand(1..100)
    end

    def add_dropdown_field_value(data_hash, field)
      field_name = field_name_without_account_suffix(field)
      dropdown_values = field.reload.picklist_values.pluck(:api_name)
      return unless dropdown_values.any?
      selected_value = dropdown_values.sample
      data_hash[field_name] = extract_api_name_value(selected_value)
    end

    def add_date_field_value(data_hash, field)
      data_hash[field_name_without_account_suffix(field)] = Time.zone.today.to_s
    end

    def add_decimal_field_value(data_hash, field)
      data_hash[field_name_without_account_suffix(field)] = rand(1.0..100.0).round(2)
    end

    def add_nested_field_values(data_hash, field)
      nested = field.reload
      return if nested.picklist_values.blank?
      level1_choice = nested.picklist_values.first
      data_hash[field_name_without_account_suffix(nested)] = extract_api_name_value(level1_choice.api_name)
      add_nested_level2_value(data_hash, nested, level1_choice)
      add_nested_level3_value(data_hash, nested, level1_choice)
    end

    def add_nested_level2_value(data_hash, nested_field, level1_choice)
      return if level1_choice.sub_picklist_values.blank?
      nested_field.nested_fields.each do |nested_field_obj|
        next unless nested_field_obj.level == 2
        field_name = field_name_without_account_suffix(nested_field_obj)
        level2_api_name = extract_api_name_value(level1_choice.sub_picklist_values.first.api_name)
        data_hash[field_name] = level2_api_name
      end
    end

    def add_nested_level3_value(data_hash, nested_field, level1_choice)
      return if level1_choice.sub_picklist_values.blank?
      level2_choice = level1_choice.sub_picklist_values.first
      return if level2_choice.item_picklist_values.blank?
      nested_field.nested_fields.each do |nested_field_obj|
        next unless nested_field_obj.level == 3
        field_name = field_name_without_account_suffix(nested_field_obj)
        level3_api_name = extract_api_name_value(level2_choice.item_picklist_values.first.api_name)
        data_hash[field_name] = level3_api_name
      end
    end

    def problem_params_with_all_fields(custom_fields = nil, options = {})

      params = problem_params_with_all_default_fields(options)
      if custom_fields
        custom_field_values = generate_custom_field_values(custom_fields)
        params[:custom_fields] = custom_field_values
      else
      end
      params
    end

    def cleanup_custom_fields(custom_fields)
      return unless custom_fields.is_a?(Hash)
      custom_fields.values.each { |field| field.destroy if field.respond_to?(:destroy) }
      clear_problem_custom_field_caches
    end

    def create_business_rule_for_custom_field(custom_field, options = {})
      field_name = custom_field.name
      condition = options[:condition] || { name: 'status', operator: 'is', value: '1' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      create_problem_business_rule_with_default_fields(name: options[:name] || "BR for #{field_name}", rule_data: { condition_data: { all: [condition] }, action_data: { action: [{ name: [field_name], property: options[:action] || 'mandate' }] } })
    end

    def create_user_draft_attachment(filename = 'attachment.txt', filetype = 'plain/text')
      file = fixture_file_upload(filename, filetype, :binary)
      attachment = @account.safe_send(:attachments).build({ content: file, attachable_type: 'UserDraft' })
      attachment.content_file_size = file.size
      attachment.skip_virus_detection = true
      attachment.save
      attachment
    end

    def create_config_item_for_problem
      item_type = @account.ci_types.first
      item_type = @account.ci_types.create!(name: 'Test CI Type', description: 'Test CI Type for problems') unless item_type
      config_item = item_type.config_items.build(name: Faker::Name.name)
      config_item.save!
      config_item
    end

    def problem_params_with_attachments(options = {})
      params = problem_params_with_all_default_fields(options)
      params[:attachments] = options[:attachment_ids] if options[:attachment_ids]
      params[:cloud_attachments] = options[:cloud_attachments] if options[:cloud_attachments]
      params
    end

    def problem_params_with_assets(options = {})
      params = problem_params_with_all_default_fields(options)
      params[:assets] = options[:asset_display_ids].map { |id| { display_id: id } } if options[:asset_display_ids]
      params
    end

    def problem_params_with_attachments_and_assets(options = {})
      params = problem_params_with_all_default_fields(options)
      params[:attachments] = options[:attachment_ids] if options[:attachment_ids]
      params[:assets] = options[:asset_display_ids].map { |id| { display_id: id } } if options[:asset_display_ids]
      params
    end

    def create_business_rule_for_attachments(options = {})
      condition = options[:condition] || { name: 'priority', operator: 'is', value: '4' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      create_problem_business_rule_with_default_fields(name: options[:name] || 'BR for Attachments', rule_data: { condition_data: { all: [condition] }, action_data: { action: [{ name: ['attachment_ids'], property: options[:action] || 'mandate' }] } })
    end

    def create_business_rule_for_assets(options = {})
      condition = options[:condition] || { name: 'impact', operator: 'is', value: '3' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      create_problem_business_rule_with_default_fields(name: options[:name] || 'BR for Assets', rule_data: { condition_data: { all: [condition] }, action_data: { action: [{ name: ['config_item_ids'], property: options[:action] || 'mandate' }] } })
    end

    def assert_attachments_present(problem, expected_count = nil)
      expect(problem.attachments).to be_present
      expect(problem.attachments.count).to eq(expected_count) if expected_count
    end

    def assert_assets_present(problem, expected_display_ids = nil)
      expect(problem.config_items).to be_present
      expect(problem.associated_assets).to match_array(expected_display_ids) if expected_display_ids
    end

    def problem_params_with_planning_dates(options = {})
      params = problem_params_with_all_default_fields(options)
      params[:planned_start_date] = options[:planned_start_date] if options[:planned_start_date]
      params[:planned_end_date] = options[:planned_end_date] if options[:planned_end_date]
      params[:planned_effort] = options[:planned_effort] if options[:planned_effort]
      params
    end

    def create_business_rule_for_planning_dates(options = {})
      condition = build_planning_dates_condition(options)
      action = options[:action] || 'mandate'
      actions = [
        build_start_date_action(action, options),
        build_end_date_action(options[:end_date_action] || 'mandate', options)
      ]

      create_problem_business_rule_with_default_fields(
        name: options[:name] || 'BR for Planning Dates',
        rule_data: {
          condition_data: { all: [condition] },
          action_data: { action: actions }
        }
      )
    end

    def build_planning_dates_condition(options)
      condition = options[:condition] || { name: 'priority', operator: 'is', value: '3' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      condition
    end

    def build_start_date_action(action, options)
      action_hash = { name: ['planned_start_date'], property: action }
      action_hash[:values] = [options[:start_date_value] || (DateTime.now + 2.days).utc.iso8601] if action == 'populate'
      action_hash
    end

    def build_end_date_action(end_date_action, options)
      action_hash = { name: ['planned_end_date'], property: end_date_action }
      action_hash[:values] = [options[:end_date_value] || (DateTime.now + 7.days).utc.iso8601] if end_date_action == 'populate'
      action_hash
    end

    def create_business_rule_for_due_by(options = {})
      condition = options[:condition] || { name: 'priority', operator: 'is', value: '4' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      action = options[:action] || 'mandate'
      action_data = if action == 'populate'
        { action: [{ name: ['due_by'], property: action, values: [options[:populate_value] || (DateTime.now + 5.days).utc.iso8601] }] }
      else
        { action: [{ name: ['due_by'], property: action }] }
      end
      create_problem_business_rule_with_default_fields(name: options[:name] || 'BR for Due By', rule_data: { condition_data: { all: [condition] }, action_data: action_data })
    end

    def create_business_rule_for_planned_effort(options = {})
      condition = options[:condition] || { name: 'priority', operator: 'is', value: '4' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      action = options[:action] || 'mandate'
      action_data = if action == 'populate'
        { action: [{ name: ['planned_effort'], property: action, values: [options[:populate_value] || '4h 30m'] }] }
      else
        { action: [{ name: ['planned_effort'], property: action }] }
      end
      create_problem_business_rule_with_default_fields(name: options[:name] || 'BR for Planned Effort', rule_data: { condition_data: { all: [condition] }, action_data: action_data })
    end

    def assert_planning_dates_present(problem)
      expect(problem.planned_start_date).to be_present
      expect(problem.planned_end_date).to be_present
      expect(problem.planned_end_date).to be > problem.planned_start_date
    end

    def problem_params_with_analysis_fields(options = {})
      { problem_cause: { description: options[:problem_cause] || '<div>Root cause analysis</div>' }, problem_symptom: { description: options[:problem_symptom] || '<div>Symptom description</div>' }, problem_impact: { description: options[:problem_impact] || '<div>Impact analysis</div>' } }
    end

    def create_business_rule_for_analysis_fields(options = {})
      condition = options[:condition] || { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      action = options[:action] || 'mandate'
      actions = [{ name: ['problem_cause'], property: action }, { name: ['problem_symptom'], property: action }, { name: ['problem_impact'], property: action }]
      create_problem_business_rule_with_default_fields(name: options[:name] || 'BR - Mandate Analysis Fields', rule_data: { condition_data: { all: [condition] }, action_data: { action: actions } }, form_type: options[:form_type] || BusinessRules::Constants::FORM_TYPE[:edit_form])
    end

    def assert_analysis_fields_present(problem, expected_values = {})
      verify_analysis_fields_exist(problem)
      verify_analysis_field_descriptions(problem, expected_values)
    end

    def verify_analysis_fields_exist(problem)
      expect(problem.problem_cause).to be_present
      expect(problem.problem_symptom).to be_present
      expect(problem.problem_impact).to be_present
    end

    def verify_analysis_field_descriptions(problem, expected_values)
      verify_field_description(problem.problem_cause, expected_values[:problem_cause], 'Root cause analysis')
      verify_field_description(problem.problem_symptom, expected_values[:problem_symptom], 'Symptom description')
      verify_field_description(problem.problem_impact, expected_values[:problem_impact], 'Impact analysis')
    end

    def verify_field_description(field, expected_value, default_value)
      expected = expected_value || default_value
      expect(field.description).to include(expected)
    end

    def create_business_rule_for_attachments_and_assets(options = {})
      condition = options[:condition] || { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      action = options[:action] || 'mandate'
      actions = [{ name: ['attachment_ids'], property: action, values: [] }, { name: ['config_item_ids'], property: action, values: [] }]
      create_problem_business_rule_with_default_fields(name: options[:name] || 'BR - Mandate Attachments and Assets', rule_data: { condition_data: { all: [condition] }, action_data: { action: actions } }, form_type: options[:form_type])
    end

    def assert_attachments_and_assets_present(problem)
      expect(problem.attachments.count).to be > 0
      expect(problem.config_items.count).to be > 0
    end

    def create_problem_for_update(options = {})
      requester = options[:requester] || add_new_user(@account)
      problem_attrs = { account: @account, email: requester.email, requester_id: requester.id, subject: options[:subject] || 'Test Problem', status: options[:status] || 1, priority: options[:priority] || 2, impact: options[:impact] || 1, workspace_id: options[:workspace_id] || @workspace.id }
      problem_attrs[:group_id] = options[:group_id] if options[:group_id]
      FactoryBot.create(:itil_problem, problem_attrs)
    end

    def create_required_custom_field(field_type, options = {})
      workspace_id = options[:workspace_id]
      field = create_custom_field('problem', { field_type: field_type, workspace_id: workspace_id })
      field.update(required: true) if options[:required]
      field.update(required_for_closure: true) if options[:required_for_closure]
      @account.clear_problem_fields_from_cache
      field
    end

    def problem_params_without_custom_field(custom_field)
      params = problem_params_with_all_default_fields
      params[:custom_fields] = {}
      params
    end

    def assert_required_field_error(response, field_name)
      expect(response.status).to eq(400)
      response_hash = JSON.parse(response.body)
      expect(response_hash).to have_key('errors')
      base_field_name = field_name.to_s.split('_')[0...-1].join('_')
      expect(response_hash['errors'].to_s).to include(base_field_name)
    end

    def create_business_rule_with_operator(field_name, operator, value, options = {})
      create_problem_business_rule_with_default_fields(name: options[:name] || "BR with #{operator}", rule_data: { condition_data: { all: [{ name: field_name, operator: operator, value: value, evaluate_on: 'problem' }] }, action_data: { action: [{ name: [options[:action_field] || 'description_html'], property: options[:action] || 'mandate' }] } })
    end

    def create_business_rule_with_any_logic(conditions, action_field = 'description_html')
      create_problem_business_rule_with_default_fields(name: 'BR with OR logic', rule_data: { condition_data: { any: conditions }, action_data: { action: [{ name: [action_field], property: 'mandate' }] } })
    end

    def create_business_rule_with_action(field_name, action_property, options = {})
      condition = options[:condition] || { name: 'status', operator: 'is', value: '1' }
      condition[:evaluate_on] = 'problem' unless condition.key?(:evaluate_on)
      action_hash = { name: [field_name], property: action_property }
      action_hash[:values] = options[:values] || []
      rule_data = { condition_data: { all: [condition] }, action_data: { action: [action_hash] } }
      create_problem_business_rule_with_default_fields(name: options[:name] || "BR with #{action_property}", rule_data: rule_data)
    end

    def create_business_rule_with_nested_logic(options = {})
      create_problem_business_rule_with_default_fields(name: 'BR with nested logic', rule_data: { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }, { any: [{ name: 'priority', operator: 'is', value: '3', evaluate_on: 'problem' }, { name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
    end

    def create_validation_business_rule(options = {})
      flags = BusinessRules::Constants::FLAGS[:is_validation]
      flags |= BusinessRules::Constants::FLAGS[:is_reversible] if options[:is_reversible]
      create_problem_business_rule_with_default_fields(name: options[:name] || 'Validation Rule', flags: flags, form_type: options[:form_type] || BusinessRules::Constants::FORM_TYPE[:both], rule_type: options[:rule_type] || BusinessRules::Constants::RULE_TYPE[:both], rule_data: options[:rule_data] || { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
    end

    def create_form_type_business_rule(form_type, options = {})
      create_problem_business_rule_with_default_fields(name: options[:name] || "BR for #{form_type}", form_type: BusinessRules::Constants::FORM_TYPE[form_type], rule_data: options[:rule_data] || { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
    end

    def create_rule_type_business_rule(rule_type, options = {})
      create_problem_business_rule_with_default_fields(name: options[:name] || "BR for #{rule_type}", rule_type: BusinessRules::Constants::RULE_TYPE[rule_type], rule_data: options[:rule_data] || { condition_data: { all: [{ name: 'status', operator: 'is', value: '1', evaluate_on: 'problem' }] }, action_data: { action: [{ name: ['description_html'], property: 'mandate' }] } })
    end

    def assert_validation_error_blocks_submission(response, field_name = nil)
      expect(response.status).to eq(400)
      response_hash = JSON.parse(response.body)
      expect(response_hash).to have_key('errors')
      return unless field_name

      base_field_name = field_name.to_s.split('_')[0...-1].join('_')
      expect(response_hash['errors'].to_s).to include(base_field_name)
    end

    def create_business_rule_to_mandate_all_fields(custom_fields = {}, options = {})
      default_actions = build_default_field_actions(options)
      custom_actions = build_custom_field_actions(custom_fields)
      all_actions = default_actions + custom_actions

      create_business_rule_from_actions(all_actions, options)
    end

    def build_default_field_actions(options)
      base_actions = %w[subject description_html status priority impact group_id
                                department_id requester_id workspace_id attachment_ids
                                config_item_ids].map { |field| { name: [field], property: 'mandate' } }

      base_actions += %w[planned_start_date planned_end_date planned_effort].map { |field| { name: [field], property: 'mandate' } } if options[:include_edit_only_fields]

      base_actions
    end

    def build_custom_field_actions(custom_fields)
      custom_fields.each_with_object([]) do |(_, custom_field), actions|
        next unless custom_field
        actions << { name: [custom_field.name], property: 'mandate' }
      end
    end

    def create_business_rule_from_actions(actions, options)
      br_options = {
        name: options[:name] || 'BR - Mandate All Fields',
        rule_data: {
          condition_data: { all: [{ name: 'priority', operator: 'is', value: '4', evaluate_on: 'problem' }] },
          action_data: { action: actions }
        }
      }
      br_options[:form_type] = options[:form_type] if options[:form_type]
      create_problem_business_rule_with_default_fields(br_options)
    end

    def problem_params_with_all_fields(custom_fields = {}, options = {})
      params = problem_params_with_all_default_fields(options)
      params[:custom_fields] = generate_custom_field_values(custom_fields) unless custom_fields.empty?
      params[:attachments] = options[:attachments] if options[:attachments]
      if options[:config_items]
        params[:assets] = options[:config_items].map { |ci| { display_id: ci.display_id } }
      elsif options[:asset_display_ids]
        params[:assets] = options[:asset_display_ids].map { |id| { display_id: id } }
      end
      params
    end
  end
end
