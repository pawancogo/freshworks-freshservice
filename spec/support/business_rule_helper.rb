# frozen_string_literal: true
module BusinessRuleHelper
  def destroy_all_business_rules
    Account.current.business_rules.destroy_all
  end

  # rubocop:disable Metrics/AbcSize
  def create_business_rule(options = {})
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    business_rule = Account.current.business_rules.new

    business_rule.tap do |br|
      br.name = options.dig(:name) || Faker::Lorem.words(number: 10).join(' ')
      br.description = Faker::Lorem.paragraph
      br.module_type = options.dig(:module_type) || BusinessRules::Constants::MODULE_TYPE[:ticket]
      br.user_type = options.dig(:user_type) || BusinessRules::Constants::USER_TYPE[:agent]
      br.form_type = options.dig(:form_type) || 3
      br.item_id = options.dig(:item_id) || nil
      br.rule_data = options.dig(:rule_data) || {action_data: {action: [{name: ['group_id'], property: 'mandate'}]}, condition_data: {all: nil}}
      br.state = options.dig(:state) || 3
      br.flags = options.dig(:flags) || 13
      br.rule_type = options.dig(:rule_type) || 3
      br.position = 1
      br.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      br.save! if br.valid?
    end
  end
  # rubocop:enable Metrics/AbcSize
end
