def random_change_field_response(action)
  {
    "actor": { "type": "0", "id": @agent.id, "name": @agent.name },
    "timestamp": 3.days.ago.to_f,
    "action": action,
    "ip_address": random_ip,
    "content": {
      "type": "change_field",
      "properties": {
        "id": "1",
        "label": Faker::Name.name,
        "default": [true, false].sample
      },
      "changes": {}
    }
  }
end

def random_change_lifecycle_response(type, subtype = nil)
  {
    "actor": { "type": "0", "id": @agent.id, "name": @agent.name },
    "timestamp": 3.days.ago.to_f,
    "action": "update",
    "ip_address": random_ip,
    "content": {
      "type": "change_lifecycle",
      "properties": {
        "id": "1",
        "name": Faker::Name.name,
      },
      "changes": random_change_lifecycle_changes(type, subtype)
    }
  }
end

def random_change_lifecycle_changes(type, subtype = nil)
  case type
  when 'status'
    case subtype
    when 'active'
      { :toggled => true, :status => [ "*", {"id": StateMachine::StateFlow::STATES[:active], "name": "active"} ] }
    when 'inactive'
      { :toggled => true, :status => [ "*", {"id": StateMachine::StateFlow::STATES[:inactive], "name": "inactive"} ] }
    when 'published'
      { :status => [ "*", {"id": StateMachine::StateFlow::STATES[:active], "name": "active"} ] }
    end
  when 'state_list'
    case subtype
    when 'added'
      { :state_list => { :added => [{ "id": Random.rand(1000), "name": Faker::Lorem.characters(number: 30) }] } }
    when 'removed'
      { :state_list => { :removed => [{ "id": Random.rand(1000), "name": Faker::Lorem.characters(number: 30) }] } }
    end  
  when 'reordered_states'
    { :reordered_states => true }
  when 'state_transitions'
    case subtype
    when 'added'
      { :state_transitions => { :added => [{ "id": Random.rand(1000), "name": Faker::Lorem.characters(number: 30) }] } }
    when 'removed'
      { :state_transitions => { :removed => [{ "id": Random.rand(1000), "name": Faker::Lorem.characters(number: 30) }] } }
    end 
  when 'state_properties'
    { :state_properties => { :field_lock_config => [ "*", [{ "id": Random.rand(1000), "name": Faker::Lorem.characters(number: 30) },{ "id": Random.rand(1000), "name": Faker::Lorem.characters(number: 30) }]] } }
  end
end

def random_ip
  IPAddr.new(rand(2**32), Socket::AF_INET).to_s
end