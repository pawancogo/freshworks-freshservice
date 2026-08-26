# frozen_string_literal: true
module SlaPolicyHelper
  include UsersHelper
  SLA_ATTRIBUTES = [:name, :id, :description, :sla_details_attributes, :conditions, :escalations, :active, :workspace_id]

  def change_sla_policy_params(params = {})
    sla = default_sla_params
    update_sla_params(sla, params)
  end

  def problem_sla_policy_params(params = {})
    sla = default_sla_params.merge(conditions: problem_sla_conditions)
    update_sla_params(sla, params)
  end

  def problem_sla_conditions
    {
      all: [
        {
          name: 'priority',
          operator: 'includes',
          value: %W[#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]} #{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}],
          evaluate_on: 'problem'
        }
      ]
    }
  end

  def default_sla_params
    {
      name: Faker::Lorem.characters(number: 10),
      description: Faker::Lorem.paragraph,
      sla_details_attributes: change_sla_detail_params,
      conditions: change_sla_conditions,
      escalations: escalation_params,
      active: true
    }
  end

  def update_sla_params(sla, params)
    SLA_ATTRIBUTES.each do |key|
      case key
      when :sla_details_attributes
        sla[key] = change_sla_detail_params(params[key]) if params[key]
      when :conditions
        sla[key] = change_sla_conditions(params[key]) if params[key]
      when :escalations
        sla[key] = escalation_params(params[key]) if params[key]
      else
        sla[key] = params[key] if params.key? key
      end
    end
    sla
  end

  def change_sla_detail_params(params = [])
    details = []
    params = (params.presence || [])
    len = params.present? ? params.length : 1
    len.times do |i|
      details << (params[i].presence || sample_sla_detail_param)
    end
    details
  end

  def change_sla_conditions(params = {})
    params.presence ||
      {
        'all': [
          { 'name' => 'impact', 'operator' => 'includes', 'value' => %W[#{TicketConstants::IMPACT_KEYS_BY_NAME["low"]} #{TicketConstants::IMPACT_KEYS_BY_NAME["medium"]}], 'evaluate_on' => 'change' },
          { 'name' => 'priority', 'operator' => 'includes', 'value' => %W[#{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:urgent]} #{TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]}], 'evaluate_on' => 'change' }
        ]
      }
  end

  def sample_sla_detail_param
    { name: 'SLA for High Priority', resolution_time_unit: 2, resolution_time: -12000, escalation_enabled: false, override_bhrs: false, priority: 4 }
  end

  def escalation_params(params = {})
    params.presence || { 'resolution' => { '1' => { time: '0', agents_id: [@agent1.try(:id) || add_test_agent(@account).id], ag_list: [@account.groups_from_cache.sample.id] }, '2' => { time: '1800', agents_id: [@agent2.try(:id) || add_test_agent(@account).id], ag_list: [@account.groups_from_cache.sample.id] } } }
  end

  def create_change_sla_policy(params = change_sla_policy_params)
    create_sla_policy(params)
  end

  def create_problem_sla_policy(params = problem_sla_policy_params)
    create_sla_policy(params.merge(parent_entity: 'problem'))
  end

  def create_sla_policy(params)
    sla_policy = build_sla_policy(params)
    sla_policy.save(validate: false)
    create_sla_details(params, sla_policy)
    sla_policy.reload
  end

  def build_sla_policy(params)
    FactoryBot.build(
      :sla_policies,
      name: params[:name] || Faker::Lorem.words(number: 5).join,
      description: params[:description] || Faker::Lorem.paragraph,
      account_id: @account.id,
      conditions: (params[:conditions] || change_sla_conditions).with_indifferent_access,
      escalations: build_escalations(params),
      parent_entity: params[:parent_entity] || 'change',
      workspace_id: params[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id,
    )
  end

  def build_escalations(params)
    (params[:escalations] || default_escalations).with_indifferent_access
  end

  def default_escalations
    {
      'resolution' => {
        '1' => {
          time: '900',
          agents_id: [@agent1.try(:id) || add_test_agent(@account).id],
          'ag_list' => [@account.groups_from_cache.sample.id]
        }
      }
    }
  end

  def create_sla_details(params, sla_policy)
    (params[:sla_details] || change_sla_details_params).each_pair do |k, v|
      create_change_sla_detail(k, v, sla_policy)
    end
  end

  def create_change_sla_detail(level, priority, sla_policy)
    sla_detail = FactoryBot.build(:sla_details, name: "SLA for #{priority} priority", priority: "#{level}",
                                   response_time: '900', resolution_time: '900', account_id: @account.id,
                                   override_bhrs: 'false', escalation_enabled: '1', sla_policy_id: sla_policy.id)
    sla_detail.save(validate: false)
    sla_detail
  end

  def change_sla_details_params
    TicketConstants::PRIORITY_TOKEN_BY_KEY
  end

  def invert_position(policies)
    hash = {}
    i, j = 0, policies.length - 1
    while i < j
      hash[policies[i].id] = policies[j].position
      hash[policies[j].id] = policies[i].position
      i += 1
      j -= 1
    end
    hash
  end

  def esm_before
    allow(@controller).to(receive(:check_privilege).and_return(true))
    @primary_ws = @account.workspaces.primary_workspace
    @primary_ws.make_current
  end

  def reset_sla_service(item)
    item.remove_instance_variable(:@sla_service) if item.instance_variable_defined?(:@sla_service)
  end

  def build_sla_ola_params(condition:, type:, client:, agent:)
    name = case type
           when :sla
             "High Priority SLA #{Faker::Alphanumeric.alphanumeric(number: 5).upcase}"
           when :ola
             "High Priority OLA #{Faker::Alphanumeric.alphanumeric(number: 5).upcase}"
           else
             "High Priority Policy #{Faker::Alphanumeric.alphanumeric(number: 5).upcase}"
    end

    description = (type == :sla) ?
                    "Automatically escalates high priority tickets #{Time.current.strftime('%H:%M:%S')}" :
                    "Automatically escalates high priority task #{Time.current.strftime('%H:%M:%S')}"

    {
      name: name,
      description: description,
      conditions: JSON.parse(condition),
      workspace_id: client.display_id,
      parent_entity: 'ticket',
      escalations: {}
    }
  end

  def compose_ticket_requester_workspace_condition(client = nil, requester_group_id)
    client ||= Account.current.workspaces.current
    conditions_array = []
    conditions_array << { name: 'workspace_id', value: [client.display_id.to_s], operator: 'includes', evaluate_on: 'ticket' }
    conditions_array << { name: 'requester_group_ids', operator: 'includes', value: [requester_group_id.to_s], evaluate_on: 'requester' }
    conditions_array << { name: "custom_text1_#{account.id}", operator: 'is', value: 'custom_text1', field_type: 'custom_text', evaluate_on: 'ticket' }
    conditions_array << { name: 'custom_number', operator: 'is', value: '12345', field_type: 'custom_number', evaluate_on: 'workspace' }
    conditions_array << { name: 'custom_text1', operator: 'is', value: 'custom_text1', field_type: 'custom_text', evaluate_on: 'requester' }
    { all: conditions_array }.to_json
  end

  def compose_email_domain_condition
    conditions_array = []
    conditions_array << { name: 'email_domain', operator: 'includes', value: 'amazon.com', field_type: 'custom_text', evaluate_on: 'workspace' }
    { all: conditions_array }.to_json
  end

  def compose_basic_ticket_requester_condition
    conditions_array = []
    conditions_array << { name: 'custom_text1', operator: 'is', value: 'custom_text1', field_type: 'custom_text', evaluate_on: 'requester' }
    conditions_array << { name: "custom_text2_#{account.id}", operator: 'is', value: 'custom_text2', field_type: 'custom_text', evaluate_on: 'ticket' }
    { all: conditions_array }.to_json
  end
end
