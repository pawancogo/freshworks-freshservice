# frozen_string_literal: true

require "#{Rails.root}/spec/support/group_helper.rb"
module GroupsSandboxHelper
  include GroupHelper
 ACTIONS = [:deleted, :modified, :added]

  def group_data
    group_data = {group: {deleted: {}, modified: {}, added: {}}}
    ACTIONS.each do |action|
      data = send("#{action}_group_data")
      if data.empty?
        group_data[:group].delete(action)
      else
        group_data[:group][action] = data
      end
    end
    group_data
  end

  def group_conflict_hash
    group = Account.current.groups.reload.last
    return ["parent,group,#{group.id},name"]
  end

  def group_conflict_data
    group = Account.current.groups.reload.last
    return unless group
    group.name = Faker::Name.name
    group.save
  end

  def cab_conflict_hash
    cab = Account.current.cabs.reload.last
    return ["parent,itil/cab,#{cab.id},name"]
  end

  def cab_conflict_data
    cab = Account.current.cabs.reload.last
    return unless cab
    cab.name = Faker::Name.name
    cab.save
  end

  def added_group_data
    added_group_data = {}
    3.times do
     group = create_group(Account.current, {name: Faker::Name.name})
     added_group_data.merge!({"#{group.id}.txt": Hash[group.attributes.except("account_id", "created_at", "updated_at")]})
    end
    added_group_data
  end

  def modified_group_data
    group = Account.current.groups.reload.last
    return {} unless group
    old_value = group.name
    group.name = Faker::Lorem.words(number: 1).join
    group.save ? {"#{group.id}.txt": {name: [old_value , group.name]}} : {}
  end

  def deleted_group_data
    group = Account.current.groups.reload.last
    return {} unless group
    deleted_data = {"#{group.id}.txt": Hash[group.attributes.except("account_id", "created_at", "updated_at")]}
    group.destroy ? deleted_data : {}
  end
end
