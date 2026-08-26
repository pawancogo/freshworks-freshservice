# frozen_string_literal: true
def dummy_multi_lingual_response(action, language, module_type, changes = nil)
  {
    "actor": { "type": '0', "id": @agent.id, "name": @agent.name },
    "timestamp": 3.days.ago.to_f,
    "action": action,
    "ip_address": random_ip,
    "content": {
      "type": module_type,
      "properties": {
        "id": '1',
        "language": language,
        "module_type": module_type
      },
      "changes": changes
    }
  }
end

private

def random_ip
  IPAddr.new(rand(2**32), Socket::AF_INET).to_s
end
