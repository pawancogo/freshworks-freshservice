# frozen_string_literal: true

require "#{Rails.root}/spec/support/group_helper.rb"
module RequesterGroupSandboxHelper
  include Itil::RequesterGroupHelper
  ACTIONS = [:deleted, :modified, :added]

  def requestergroup_data
    group_data = {"itil/requester_group": {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_requestergroup_data")
      if data.empty?
        group_data[:"itil/requester_group"].delete(action)
      else
        group_data[:"itil/requester_group"][action] = data
      end
    end
    group_data
  end

  def added_requestergroup_data
    added_group_data = {}
    3.times do
      group = create_requester_group(Account.current)
      added_group_data.merge!({"#{group.id}.txt": Hash[group.attributes.except('account_id', 'created_at', 'updated_at')]})
    end
    added_group_data
  end

  def modified_requestergroup_data
    group = Account.current.requester_groups.reload.last
    return {} unless group
    old_value = group.name
    group.name = Faker::Lorem.words(number: 1).join
    group.save ? {"#{group.id}.txt": {name: [old_value , group.name]}} : {}
  end

  def deleted_requestergroup_data
    group = Account.current.requester_groups.reload.last
    return {} unless group
    deleted_data = {"#{group.id}.txt": Hash[group.attributes.except('account_id', 'created_at', 'updated_at')]}
    group.destroy ? deleted_data : {}
  end
end
