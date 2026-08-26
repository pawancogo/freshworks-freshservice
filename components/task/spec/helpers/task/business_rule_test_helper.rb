# frozen_string_literal: true
require Rails.root.join('spec/support/form_field_test_helper.rb')

module Task
  module BusinessRuleTestHelper
    include FormFieldTestHelper

    MODULE_TYPE_MAP = {
      'ticket'  => ItilBusinessRule::Constants::MODULE_TYPE[:ticket_task],
      'change'  => ItilBusinessRule::Constants::MODULE_TYPE[:change_task],
      'problem' => ItilBusinessRule::Constants::MODULE_TYPE[:problem_task]
    }.freeze

    DEFAULT_EVALUATE_ON = {
      'ticket'  => 'ticket_task',
      'change'  => 'change_task',
      'problem' => 'problem_task'
    }.freeze

    FIELD_TYPE_MAP = {
      'custom_text'      => :string,
      'custom_paragraph' => :text,
      'custom_number'    => :bigint,
      'custom_date'      => :date,
      'custom_decimal'   => :decimal,
      'custom_checkbox'  => :boolean,
      'custom_dropdown'  => :dropdown
    }.freeze

    def create_ticket_task_business_rule(condition_data:, action_data:, **options)
      create_task_business_rule_for('ticket', condition_data:, action_data:, **options)
    end

    def create_problem_task_business_rule(condition_data:, action_data:, **options)
      create_task_business_rule_for('problem', condition_data:, action_data:, **options)
    end

    def create_change_task_business_rule(condition_data:, action_data:, **options)
      create_task_business_rule_for('change', condition_data:, action_data:, **options)
    end

    def create_task_business_rule_for(parent_type, condition_data:, action_data:, **options)
      module_type = MODULE_TYPE_MAP[parent_type.to_s]
      raise "Invalid parent_type #{parent_type}" unless module_type

      create_task_business_rule(
        condition_data: condition_data,
        action_data: action_data,
        module_type: module_type,
        **options
      )
    end

    def create_task_business_rule_with_default_fields(parent_type = 'ticket', options = {})
      rule_data = options[:rule_data] || default_rule_data_for(parent_type)

      create_task_business_rule_for(
        parent_type,
        condition_data: condition_data_for_task_business_rule(parent_type, rule_data),
        action_data: action_data_for_task_business_rule(parent_type, rule_data),
        **options.except(:rule_data)
      )
    end

    def create_business_rule_with_task_custom_field(custom_field_or_name, condition_data:, action_data:, parent_type: 'ticket', **options)
      field_name = custom_field_or_name.is_a?(String) ? custom_field_or_name : custom_field_or_name.name
      name = options[:name] || "BR for #{field_name}"
      create_task_business_rule_for(
        parent_type,
        condition_data: condition_data,
        action_data: action_data,
        name: name,
        **options.except(:name)
      )
    end

    def task_params_with_all_default_fields(options = {})
      default_task_params.merge(options)
    end

    def task_params_without_custom_field(_custom_field)
      task_params_with_all_default_fields.merge(custom_fields: {})
    end

    def cleanup_business_rules(module_type = nil)
      types = module_type ? Array(module_type) : MODULE_TYPE_MAP.values
      Account.current.business_rules.where(module_type: types).destroy_all
    end

    def cleanup_custom_fields(*field_options)
      field_options.each { |opts| opts[:field]&.destroy if opts[:field].respond_to?(:destroy) }
      clear_task_custom_field_caches
    end

    def default_rule_data_for(parent_type)
      evaluate_on = DEFAULT_EVALUATE_ON[parent_type.to_s]

      {
        condition_data: {
          all: [{
            name: 'status',
            operator: 'is',
            value: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open].to_s,
            evaluate_on: evaluate_on
          }]
        },
        action_data: {
          action: [
            { name: %w[description], property: 'mandate' },
            { name: %w[title], property: 'mandate' }
          ]
        }
      }
    end

    def condition_data_for_task_business_rule(parent_type, rule_data)
      rule_data[:condition_data] || default_rule_data_for(parent_type)[:condition_data]
    end

    def action_data_for_task_business_rule(parent_type, rule_data)
      rule_data[:action_data] || default_rule_data_for(parent_type)[:action_data]
    end

    private

    def default_task_params
      {
        title: "Test Task - All Default Fields #{Time.zone.now.to_i}",
        description: Faker::Lorem.paragraph,
        status: Itil::ItTask::STATUS_KEYS_BY_TOKEN[:open],
        notify_before: ::Itil::ItTask::NOTIFY_TIME_KEY_BY_TOKEN[:never],
        owner_id: @agent.id,
        group_id: test_group.id,
        due_date: (DateTime.now + 2.days).utc.iso8601,
        planned_start_date: (DateTime.now + 1.day).utc.iso8601,
        planned_end_date: (DateTime.now + 3.days).utc.iso8601,
        planned_effort: '4h 30m',
        workspace_id: @workspace.display_id
      }
    end

    def create_task_business_rule(condition_data:, action_data:, module_type:, **options)
      ensure_business_rules_enabled

      rule_attributes = default_business_rule_attributes(module_type, condition_data, action_data)
      rule_attributes.merge!(options.slice(:name, :description, :user_type, :form_type, :state, :flags, :rule_type, :workspace_id, :item_id))
      rule_attributes[:name] ||= 'Task Business Rule'
      rule_attributes[:description] ||= 'Business rule for tasks'

      rule = Account.current.business_rules.new(rule_attributes)
      rule.save!
      rule
    end

    def default_business_rule_attributes(module_type, condition_data, action_data)
      {
        module_type: module_type,
        user_type: BusinessRules::Constants::USER_TYPE[:agent],
        form_type: BusinessRules::Constants::FORM_TYPE[:both],
        state: BusinessRules::Constants::STATE[:active],
        flags: 0,
        rule_type: BusinessRules::Constants::RULE_TYPE[:both],
        position: Account.current.business_rules.maximum(:position).to_i + 1,
        workspace_id: Workspace.current&.display_id || Workspace.primary_workspace_display_id,
        rule_data: { condition_data: condition_data, action_data: action_data }
      }
    end

    def build_field_options(field_type, options)
      {
        label: options[:label] || "Custom #{field_type}",
        required: options.fetch(:required, false),
        workspace_id: options[:workspace_id] ||
                      Workspace.current&.display_id ||
                      Workspace.primary_workspace_display_id,
        field_options: options[:field_options] || {}
      }.tap do |opts|
        %i[required_for_closure required_for_create column_name].each do |key|
          opts[key] = options[key] if options.key?(key)
        end
      end
    end

    def create_task_form(parent_type)
      Account.current
             .send("build_#{parent_type}_task_form",
                   name: "#{parent_type.to_s.titleize} Task Form",
                   fields: FormService::ItTaskFields.get_default_fields)
             .tap(&:save!)
    end

    def ensure_business_rules_enabled
      Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    end

    def clear_task_custom_field_caches(parent_type = :ticket)
      Account.current.clear_task_fields_from_cache(parent_type.to_sym)
    end
  end
end
