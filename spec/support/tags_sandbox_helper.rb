# frozen_string_literal: true

module TagsSandboxHelper
  ACTIONS = [:modified, :added]

  def tag_data
    tag_action_data = {"helpdesk/tag": {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_tag_data")
      unless data.present?
        tag_action_data['helpdesk/tag'.to_sym].delete(action)
      else
        tag_action_data['helpdesk/tag'.to_sym][action] = data
      end
    end
    tag_action_data
  end

  def added_tag_data
    tag = Helpdesk::Tag.new(name: "TagB - #{Faker::Name.name}", account_id: Account.current.id)
    tag.save
    tag.reload
    workflow_hash = {
    name: "created by #{Faker::Name.name}", description: Faker::Lorem.sentence(word_count: 2),
    status: Workflow::STATES[:active], position: nil, module_id: 1, additional_config: {1 => {c:'1', r:'1'}, 20001 => {c: '2', r: '1'}, 40001 => {c: '3', r: '1' } },
    events: [{
      wf_node: 1, data: { events: [{ name: 'ticket_action', value: 'update' }] }, flow: { 1 => 20001, 20001 => { 1 => 40001 } }, label: Faker::Lorem.sentence(word_count: 1),
      nodes: [
        filter_hash(20001, :any, 'ticket', 'tag_names', 'does_not_include', "#{tag.name}", Faker::Lorem.sentence(word_count: 1)),
        action_hash(40001, 'ticket', Faker::Lorem.sentence(word_count: 1), 'urgency', TicketConstants::URGENCY_KEYS_BY_TOKEN[:high] )
      ]}]
    }
    create_consolidated_workflow(workflow_hash)
    {"#{tag.id}.txt": Hash[tag.attributes.except('account_id')]}
  end

  def modified_tag_data
    tag =  Helpdesk::Tag.where(account_id: Account.current.id).last
    return unless tag.present?
    old_value = tag.name
    tag.update_attribute(:name, "TagMod - #{Faker::Name.name}")
    {"#{tag.id}.txt": {name: [old_value , tag.name]}}
  end
end
