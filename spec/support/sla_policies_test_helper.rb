# frozen_string_literal: true

module SlaPoliciesTestHelper
  include SlaPoliciesHelper
  include Catalog::ItemHelper
  include GroupsTestHelper
  include DepartmentsTestHelper

  def quick_create_sla_policy
    company = create_company
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
                                   conditions: { group_id: ['1'], company_id: ["#{company.id}"] })
    sla_policy.save(validate: false)
    sla_policy
  end

  def create_sla_policy_with_only_company_ids
    company = create_company
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, description: Faker::Lorem.paragraph, account_id: @account.id,
                                   conditions: { company_id: ["#{company.id}"] })
    sla_policy.save(validate: false)
    sla_policy
  end

  def create_sla_policy_with_only_group_ids
    group = create_group(Account.current)
    sla_policy = FactoryBot.build(:sla_policies, name: Faker::Lorem.words(number: 5).join, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID, description: Faker::Lorem.paragraph, account_id: @account.id,
                                   conditions: { group_id: ["#{group.id}"] })
    sla_policy.save(validate: false)
    sla_policy
  end

  def create_sla_policy_with_all_conditions(new_agent, workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
    dept = create_itil_department
    group = create_group(Account.current)
    service_category = create_service_category
    item1 = create_service_item(service_category.id)
    item2 = create_service_item(service_category.id)
    sla_policy = build_sla_policy_factory(workspace_id, new_agent, group, [item1.id, item2.id], dept)
    sla_policy.save(validate: false)
    priority_details = { '4' => { level: 'urgent'}, '3' => { level: 'high' }, '2' => { level: 'medium' }, '1' => { level: 'low' }}
    create_sla_details_by_priority(sla_policy, priority_details)
    sla_policy
  end

  def create_sla_details_by_priority(sla_policy, priority_details)
    priority_details.each_pair do |k, v|
      sla_details = FactoryBot.build(
        :sla_details,
        name: "SLA for #{v[:level]} priority",
        priority: "#{k}",
        response_time: '900',
        resolution_time: '900',
        account_id: @account.id,
        override_bhrs: 'false',
        escalation_enabled: '1',
        sla_policy_id: sla_policy.id
      )
      sla_details.save(validate: false)
    end
  end

  def build_sla_policy_factory(workspace_id, agent, group, catalog_items, department)
    FactoryBot.build(
      :sla_policies,
      name: Faker::Lorem.characters(number: 30),
      description: Faker::Lorem.paragraph,
      account_id: @account.id,
      workspace_id: workspace_id,
      datatype: { ticket_type: 'text' },
      conditions: {
        'group_id' => [group.id],
        'product_id' => [1, 2],
        'source' => [1, 2],
        'ticket_type' => ['Incident', 'Service Request'],
        'department_id' => ["#{department.id}"],
        'requested_parent_catalog_item' => { ids: catalog_items }
      },
      escalations: {
        response:  { '1' => { time: '1800', agents_id: [agent.id.to_s] }},
        resolution: { '1' => { time: '3600', agents_id: [agent.id.to_s] }}
      }
    )
  end

  def sla_policies_index_pattern(sla_policies_array)
    sla_policies_list = []
    sla_policies_array.each do |sla_policy|
      sla_policies_list << sla_policy_pattern(sla_policy)
    end
    {
      sla_policies: sla_policies_list
    }
  end

  def sla_policy_pattern(sla_policy)
    sla_targets = []
    sla_policy.sla_details.each do |sla_detail|
      sla_targets << {
        priority: sla_detail.priority,
        escalation_enabled: sla_detail.escalation_enabled,
        respond_within: sla_detail.response_time,
        resolve_within: sla_detail.resolution_time,
        business_hours: !sla_detail.override_bhrs
      }
    end
    {
      id: Integer,
      name: sla_policy.name,
      description: sla_policy.description,
      position: sla_policy.position,
      is_default: sla_policy.is_default,
      workspace_id: sla_policy.workspace_id,
      active: sla_policy.active,
      deleted: sla_policy.deleted,
      sla_targets: sla_targets,
      applicable_to: sla_policy.fetch_conditions,
      escalation: sla_policy.fetch_escalations,
      parent_entity: sla_policy.parent_entity,
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}
    }
  end

  # Helpers
  def v2_sla_policy_payload
    sla_policy_params.to_json
  end

  def v1_sla_policy_payload
    { helpdesk_sla_policy: v1_sla_policy_params }.to_json
  end

  # private
  def sla_policy_params
    company_ids = Company.first(2).map(&:id)
    if company_ids.empty?
      2.times { create_company }
      company_ids = Company.first(2).map(&:id)
    end
    { applicable_to: { company_ids: company_ids } }
  end

  def v1_sla_policy_params
    company_ids = Company.first(2).map(&:id).join(',')
    if company_ids.blank?
      2.times do
        create_company
      end
      company_ids = Company.first(2).map(&:id).join(',')
    end
    { conditions: { company_id: company_ids } }
  end
end
