# frozen_string_literal: true
class Itil::AnnouncementBlueprint < ApplicationBlueprint

  view :public_api do
    fields :id, :title, :grouped_visibility_options, :visible_in_portal, :additional_config, :workspace_id
    field  :user_id, name: :created_by
    field :planned_start_date, name: :visible_from
    field :planned_end_date, name: :visible_till
    field  :body do |announcement|
      announcement.first_post&.body
    end
    field  :body_html do |announcement|
      announcement.first_post&.body_html
    end
    field :visibility do |announcement|
      announcement.visible_to.to_s
    end
    field :state do |announcement, options|
      if announcement.active?
        :active
      elsif announcement.planned_start_date > Time.zone.now
        :scheduled
      elsif announcement.planned_end_date <= Time.zone.now
        :archived
      end
    end
    field :groups do |announcement|
      announcement.accessibles.collect {|accessible| accessible.accessible_id if accessible.requester_group? }.compact if announcement.group_visible?
    end
    field :departments, account_mode: :itsm do |announcement|
      announcement.accessibles.collect {|accessible| accessible.accessible_id if accessible.department? }.compact if announcement.group_visible?
    end
    field :agent_groups do |announcement|
      announcement.accessibles.collect { |accessible| accessible.accessible_id if accessible.agent_group? }.compact if announcement.group_visible?
    end
    field :visible_to_workspace_ids, account_mode: :msp do |announcement|
      announcement.accessibles.filter_map { |accessible| accessible.accessible_id if accessible.visible_workspace? } if announcement.group_visible?
    end
    field :is_read do |announcement, options|
      !!(options[:is_read] || options[:read_announcements]&.include?(announcement.id.to_s))
    end
    field :send_email do |announcement| 
      announcement.send_email || false
    end
    field :additional_emails do |announcement|
      announcement.cc_list.present? ? announcement.cc_list.split(',').map(&:strip) : []
    end
  end

  view :support_index do
    fields :id, :title, :created_at, :planned_start_date
    association :user, blueprint: UserBlueprint, view: :support
  end

  view :support_show do
    include_view :support_index
    field(:description) { |announcement| announcement.first_post&.body_html }
  end

  view :private_api do
    include_view :public_api
    excludes :created_by, :groups, :departments, :agent_groups
    field :group_ids do |announcement|
      announcement.accessibles.collect { |accessible| accessible.accessible_id if accessible.requester_group? }.compact if announcement.group_visible?
    end
    field :department_ids, account_mode: :itsm do |announcement|
      announcement.accessibles.collect { |accessible| accessible.accessible_id if accessible.department? }.compact if announcement.group_visible?
    end
    field :agent_group_ids do |announcement|
      announcement.accessibles.collect { |accessible| accessible.accessible_id if accessible.agent_group? }.compact if announcement.group_visible?
    end
    field  :user_id, name: :created_by_id
  end
end
