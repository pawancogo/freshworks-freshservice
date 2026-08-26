# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Users::PortalMapper, type: :unit do
  include ContactFieldsHelper
  before do
    Account.first.make_current
  end

  let(:cond_all_json) do
    <<~JSON
      {
        "all": [
          {
            "any": [
              { "name": "first_name", "operator": "is", "value": "Alice", "evaluate_on": "user" },
              { "name": "first_name", "operator": "is", "value": "Bob",   "evaluate_on": "user" }
            ]
          },
          {
            "all": [
              { "name": "vip_user",  "operator": "selected", "evaluate_on": "user" },
              { "name": "job_title", "operator": "contains", "value": "Engineer", "evaluate_on": "user" }
            ]
          }
        ]
      }
    JSON
  end

  let(:cond_any_json) do
    <<~JSON
      {
        "any": [
          {
            "all": [
              { "name": "first_name", "operator": "is", "value": "Carol", "evaluate_on": "user" },
              { "name": "last_name",  "operator": "starts_with", "value": "Sm", "evaluate_on": "user" }
            ]
          },
          {
            "any": [
              { "name": "job_title",   "operator": "is", "value": "CEO", "evaluate_on": "user" },
              { "name": "location_id", "operator": "does_not_include", "value": [999], "evaluate_on": "user" }
            ]
          }
        ]
      }
    JSON
  end

  let(:cond_user_type_agent_json) do
    <<~JSON
      {
        "all": [
          { "name": "helpdesk_agent", "operator": "is", "value": "true", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cond_user_type_requester_json) do
    <<~JSON
      {
        "all": [
          { "name": "helpdesk_agent", "operator": "is", "value": "false", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:email_is_json) do
    <<~JSON
      {
        "all": [
          { "name": "email_domain", "operator": "is", "value": "acme.com", "evaluate_on": "user", "lhs_field_type": "listArray" }
        ]
      }
    JSON
  end

  let(:email_is_not_json) do
    <<~JSON
      {
        "all": [
          { "name": "email_domain", "operator": "is_not", "value": "acme.com", "evaluate_on": "user", "lhs_field_type": "listArray" }
        ]
      }
    JSON
  end

  let(:email_includes_json) do
    <<~JSON
      {
        "all": [
          { "name": "email_domain", "operator": "includes", "value": ["acme.com", "corp.net"], "evaluate_on": "user", "lhs_field_type": "listArray" }
        ]
      }
    JSON
  end

  let(:email_does_not_include_json) do
    <<~JSON
      {
        "all": [
          { "name": "email_domain", "operator": "does_not_include", "value": ["acme.com", "corp.net"], "evaluate_on": "user", "lhs_field_type": "listArray" }
        ]
      }
    JSON
  end

  let(:cf_text_contains_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_kastamtext", "operator": "contains", "value": "Engineer", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cf_text_starts_with_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_kastamtext", "operator": "starts_with", "value": "Senior", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cf_text_is_not_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_kastamtext", "operator": "is_not", "value": "Manager", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cf_dropdown_is_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_customdroplocation", "operator": "is", "value": "HQ", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cf_dropdown_is_not_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_customdroplocation", "operator": "is_not", "value": "Remote", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cf_dropdown_includes_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_customdroplocation", "operator": "includes", "value": ["HQ", "Remote"], "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cf_dropdown_does_not_include_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_customdroplocation", "operator": "does_not_include", "value": ["Remote"], "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cf_dropdown_is_empty_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_customdroplocation", "operator": "is_empty", "value": "", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  let(:cf_dropdown_is_not_empty_json) do
    <<~JSON
      {
        "all": [
          { "name": "cf_customdroplocation", "operator": "is_not_empty", "value": "", "evaluate_on": "user" }
        ]
      }
    JSON
  end

  describe '.portal_accessible_for?' do
    let(:portal) { Portal.new }

    def build_login_config(configs)
      Portal::LoginConfig.new(login_type: :specific, login_configs: configs)
    end

    def parsed(cond_json)
      JSON.parse(cond_json)
    end

    def build_one_level(condition_key, conditions)
      { condition_key => conditions }
    end

    def build_two_level(outer_key, inner_key, inner_conditions)
      { outer_key => [{ inner_key => inner_conditions }] }
    end

    it 'returns true when login type is all users' do
      user = User.new(first_name: 'Nora', job_title: 'Engineer', vip_user: false)
      login_config = Portal::LoginConfig.new(login_type: :all, login_configs: {})

      expect(
        described_class.portal_accessible_for?(
          user: user,
          login_config: login_config,
          portal: portal
        )
      ).to eq(true)
    end

    it 'returns true when no login configs are present' do
      user = User.new(first_name: 'Nora', job_title: 'Engineer', vip_user: false)
      login_config = Portal::LoginConfig.new(login_type: :specific, login_configs: {})

      expect(described_class.portal_accessible_for?(user: user, login_config: login_config, portal: portal)).to eq(true)
    end

    context 'condition combinations (max two levels)' do
      it 'supports one-level AND and OR groups' do
        user = User.new(first_name: 'Alice', last_name: 'Smiley', job_title: 'Engineer', vip_user: true)
        non_match = User.new(first_name: 'Alice', last_name: 'Lee', job_title: 'Engineer', vip_user: false)
        all_conditions = build_one_level(:all, [
          { name: 'first_name', operator: 'is', value: 'Alice', evaluate_on: 'user' },
          { name: 'vip_user', operator: 'selected', evaluate_on: 'user' }
        ])
        any_conditions = build_one_level(:any, [
          { name: 'last_name', operator: 'starts_with', value: 'Sm', evaluate_on: 'user' },
          { name: 'job_title', operator: 'is', value: 'CEO', evaluate_on: 'user' }
        ])

        expect(described_class.portal_accessible_for?(user: user, login_config: build_login_config(all_conditions), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user, login_config: build_login_config(any_conditions), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: non_match, login_config: build_login_config(all_conditions), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: non_match, login_config: build_login_config(any_conditions), portal: portal)).to eq(false)
      end

      it 'supports two-level AND -> AND groups' do
        user = User.new(first_name: 'Alice', job_title: 'Senior Engineer')
        non_match = User.new(first_name: 'Alice', job_title: 'Manager')
        config = build_two_level(:all, :all, [
          { name: 'first_name', operator: 'is', value: 'Alice', evaluate_on: 'user' },
          { name: 'job_title', operator: 'contains', value: 'Engineer', evaluate_on: 'user' }
        ])

        expect(described_class.portal_accessible_for?(user: user, login_config: build_login_config(config), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: non_match, login_config: build_login_config(config), portal: portal)).to eq(false)
      end

      it 'supports two-level AND -> OR groups' do
        user = User.new(first_name: 'Bob', job_title: 'CEO')
        non_match = User.new(first_name: 'Evan', job_title: 'CFO')
        config = build_two_level(:all, :any, [
          { name: 'first_name', operator: 'is', value: 'Bob', evaluate_on: 'user' },
          { name: 'job_title', operator: 'is', value: 'CTO', evaluate_on: 'user' }
        ])

        expect(described_class.portal_accessible_for?(user: user, login_config: build_login_config(config), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: non_match, login_config: build_login_config(config), portal: portal)).to eq(false)
      end

      it 'supports two-level OR -> OR groups' do
        user = User.new(first_name: 'Dave', job_title: 'Engineer')
        non_match = User.new(first_name: 'Eve', job_title: 'Designer')
        config = build_two_level(:any, :any, [
          { name: 'first_name', operator: 'is', value: 'Dave', evaluate_on: 'user' },
          { name: 'job_title', operator: 'is', value: 'CEO', evaluate_on: 'user' }
        ])

        expect(described_class.portal_accessible_for?(user: user, login_config: build_login_config(config), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: non_match, login_config: build_login_config(config), portal: portal)).to eq(false)
      end
    end

    context 'operators and user attributes' do
      before do
        @account = Account.current
        create_contact_field(cf_params(field_type: 'custom_text', label: 'Kastamtext'))
        create_contact_field(
          cf_params(
            field_type: 'custom_dropdown',
            label: 'Customdroplocation',
            custom_field_choices_attributes: [
              { value: 'HQ', position: 1, _destroy: 0 },
              { value: 'Remote', position: 2, _destroy: 0 },
              { value: 'Branch', position: 3, _destroy: 0 }
            ]
          )
        )
      end

      it 'evaluates user type agent/requester' do
        agent = User.new(first_name: 'Erin', helpdesk_agent: 1)
        requester = User.new(first_name: 'Finn', helpdesk_agent: 0)

        expect(described_class.portal_accessible_for?(user: agent, login_config: build_login_config(parsed(cond_user_type_agent_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: requester, login_config: build_login_config(parsed(cond_user_type_agent_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: requester, login_config: build_login_config(parsed(cond_user_type_requester_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: agent, login_config: build_login_config(parsed(cond_user_type_requester_json)), portal: portal)).to eq(false)
      end

      it 'evaluates email domain operators' do
        user_acme = User.new(first_name: 'Gina', email: 'gina@acme.com')
        user_other = User.new(first_name: 'Hank', email: 'hank@example.org')

        expect(described_class.portal_accessible_for?(user: user_acme, login_config: build_login_config(parsed(email_is_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_other, login_config: build_login_config(parsed(email_is_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_acme, login_config: build_login_config(parsed(email_is_not_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_other, login_config: build_login_config(parsed(email_is_not_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_acme, login_config: build_login_config(parsed(email_includes_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_other, login_config: build_login_config(parsed(email_includes_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_other, login_config: build_login_config(parsed(email_does_not_include_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_acme, login_config: build_login_config(parsed(email_does_not_include_json)), portal: portal)).to eq(false)
      end

      it 'evaluates custom text operators (job title parity)' do
        user_engineer = User.new(first_name: 'Ivy', custom_field: { 'cf_kastamtext' => 'Senior Engineer' })
        user_analyst = User.new(first_name: 'Jill', custom_field: { 'cf_kastamtext' => 'Junior Analyst' })
        user_manager = User.new(first_name: 'Kara', custom_field: { 'cf_kastamtext' => 'Manager' })
        text_is = build_one_level(:all, [{ name: 'cf_kastamtext', operator: 'is', value: 'Senior Engineer', evaluate_on: 'user' }])

        expect(described_class.portal_accessible_for?(user: user_engineer, login_config: build_login_config(parsed(cf_text_contains_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_analyst, login_config: build_login_config(parsed(cf_text_contains_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_engineer, login_config: build_login_config(parsed(cf_text_starts_with_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_analyst, login_config: build_login_config(parsed(cf_text_starts_with_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_analyst, login_config: build_login_config(parsed(cf_text_is_not_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_manager, login_config: build_login_config(parsed(cf_text_is_not_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_engineer, login_config: build_login_config(text_is), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_analyst, login_config: build_login_config(text_is), portal: portal)).to eq(false)
      end

      it 'evaluates custom dropdown operators' do
        user_hq = User.new(first_name: 'Kyle', custom_field: { 'cf_customdroplocation' => 'HQ' })
        user_branch = User.new(first_name: 'Liam', custom_field: { 'cf_customdroplocation' => 'Branch' })
        user_empty = User.new(first_name: 'Mona', custom_field: { 'cf_customdroplocation' => nil })
        user_remote = User.new(first_name: 'Nina', custom_field: { 'cf_customdroplocation' => 'Remote' })

        expect(described_class.portal_accessible_for?(user: user_hq, login_config: build_login_config(parsed(cf_dropdown_is_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_branch, login_config: build_login_config(parsed(cf_dropdown_is_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_branch, login_config: build_login_config(parsed(cf_dropdown_is_not_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_remote, login_config: build_login_config(parsed(cf_dropdown_is_not_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_hq, login_config: build_login_config(parsed(cf_dropdown_includes_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_branch, login_config: build_login_config(parsed(cf_dropdown_includes_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_hq, login_config: build_login_config(parsed(cf_dropdown_does_not_include_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_remote, login_config: build_login_config(parsed(cf_dropdown_does_not_include_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_empty, login_config: build_login_config(parsed(cf_dropdown_is_empty_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_hq, login_config: build_login_config(parsed(cf_dropdown_is_empty_json)), portal: portal)).to eq(false)
        expect(described_class.portal_accessible_for?(user: user_hq, login_config: build_login_config(parsed(cf_dropdown_is_not_empty_json)), portal: portal)).to eq(true)
        expect(described_class.portal_accessible_for?(user: user_empty, login_config: build_login_config(parsed(cf_dropdown_is_not_empty_json)), portal: portal)).to eq(false)
      end

      it 'returns false for stale config when a referenced field is deleted' do
        deleted_field = create_contact_field(cf_params(field_type: 'custom_text', label: 'Deletedportalfield'))
        stale_field_name = deleted_field.name
        deleted_field.destroy
        user = User.new(first_name: 'Nora')
        stale_field_condition = build_one_level(:all, [
          { name: stale_field_name, operator: 'is', value: 'Legacy Value', evaluate_on: 'user' }
        ])

        result = nil
        expect do
          result = described_class.portal_accessible_for?(
            user: user,
            login_config: build_login_config(stale_field_condition),
            portal: portal
          )
        end.not_to raise_error
        expect(result).to eq(false)
      end

      it 'evaluates job title with special characters for exact match conditions' do
        user_special_title = User.new(first_name: 'Owen', job_title: 'Sr. Manager & Team Lead')
        manager_only_condition = build_one_level(:all, [
          { name: 'job_title', operator: 'is', value: 'Manager', evaluate_on: 'user' }
        ])

        expect(
          described_class.portal_accessible_for?(
            user: user_special_title,
            login_config: build_login_config(manager_only_condition),
            portal: portal
          )
        ).to eq(false)

        special_title_exact_condition = build_one_level(:all, [
          { name: 'job_title', operator: 'is', value: 'Sr. Manager & Team Lead', evaluate_on: 'user' }
        ])

        expect(
          described_class.portal_accessible_for?(
            user: user_special_title,
            login_config: build_login_config(special_title_exact_condition),
            portal: portal
          )
        ).to eq(true)
      end

      it 'evaluates job title is-operator with exact, uppercase, and lowercase values' do
        manager_only_condition = build_one_level(:all, [
          { name: 'job_title', operator: 'is', value: 'Manager', evaluate_on: 'user' }
        ])
        user_exact = User.new(first_name: 'Paul', job_title: 'Manager')
        user_uppercase = User.new(first_name: 'Quinn', job_title: 'MANAGER')
        user_lowercase = User.new(first_name: 'Ruth', job_title: 'manager')

        expect(
          described_class.portal_accessible_for?(
            user: user_exact,
            login_config: build_login_config(manager_only_condition),
            portal: portal
          )
        ).to eq(true)
        expect(
          described_class.portal_accessible_for?(
            user: user_uppercase,
            login_config: build_login_config(manager_only_condition),
            portal: portal
          )
        ).to eq(true)
        expect(
          described_class.portal_accessible_for?(
            user: user_lowercase,
            login_config: build_login_config(manager_only_condition),
            portal: portal
          )
        ).to eq(true)
      end
    end

    it 'accepts JSON string login configs' do
      user = User.new(first_name: 'Alice', job_title: 'Senior Engineer', vip_user: true, location_id: 123)

      expect(described_class.portal_accessible_for?(user: user, login_config: build_login_config(cond_all_json), portal: portal)).to eq(true)
    end

    it 'returns false and logs when login_configs string is invalid JSON' do
      user = User.new(first_name: 'Alice', job_title: 'Engineer')
      login_config = build_login_config('invalid json {')

      expect(Rails.logger).to receive(:error).with(/Invalid JSON in login_configs/)
      expect(described_class.portal_accessible_for?(user: user, login_config: login_config, portal: portal)).to eq(false)
    end
  end
end
