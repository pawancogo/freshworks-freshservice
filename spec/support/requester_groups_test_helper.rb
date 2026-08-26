['itil/requester_group_helper.rb'].each { |file| require "#{Rails.root}/spec/support/#{file}" }
module RequesterGroupsTestHelper
	include Itil::RequesterGroupHelper
  include UsersHelper
  def requester_group_pattern(expected_output = {}, requester_group)
    requester_group_response =  requester_group_json(expected_output,requester_group)
    requester_group_response[:requester_group][:type] = manual_addition_value(requester_group.manual_addition)
    requester_group_response
  end

  def requester_group_json(expected_output, requester_group)
    {
      requester_group: {
        id: Integer,
        name: expected_output[:name] || requester_group.name,
        description: expected_output[:description] || requester_group.description,
        workspace_id: requester_group.workspace_id
      }
    }
  end

  def manual_addition_value value
    value.to_s.to_bool ? RequesterGroupConstants::REQUESTER_GROUP_TYPES[:manual] : RequesterGroupConstants::REQUESTER_GROUP_TYPES[:condition]
  end

  def requester_group_member_pattern(member)
    response = {
      id: Integer,
      name: member.name.split.first,
      email: member.email
    }
    response
  end

end
