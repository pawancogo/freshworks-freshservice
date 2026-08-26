# frozen_string_literal: true
require_relative 'requester_groups_test_helper'
require_relative Rails.root.join('spec/support/itil/announcement_helper.rb')
require_relative Rails.root.join('spec/support/departments_test_helper.rb')
module AnnouncementTestHelper
  include DepartmentsTestHelper
  include RequesterGroupsTestHelper
  include Itil::AnnouncementHelper

  def generate_announcement_with_grouped_visibility(state = nil)
    start_date, end_date = calculate_dates(state)
    announcement = FactoryBot.create(:announcement, planned_start_date_date: start_date.to_date, planned_start_date_time: start_date.strftime('%H:%M'),
        planned_end_date_date: end_date.to_date, planned_end_date_time: end_date.strftime('%H:%M'), visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:grouped_visibility], workspace_id: @account.workspaces.primary_workspace.display_id)
    FactoryBot.create(:post, user: announcement.user, topic: announcement, body_html: Faker::Lorem.paragraph)
    FactoryBot.create(:item_access_mapping, item_id: announcement.id, accessible_id: add_requester_group(@account).id,
      accessible_type: Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:requester_group])
    FactoryBot.create(:item_access_mapping, item_id: announcement.id, accessible_id: create_itil_department.id,
      accessible_type: Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:itil_department])
    announcement
  end

  def announcement_with_active_default_client_workspace(state = nil, workspace_id = Client::MSP_CLIENT_DISPLAY_ID)
    start_date, end_date = calculate_dates(state)
    announcement = FactoryBot.create(:announcement, planned_start_date_date: start_date.to_date, planned_start_date_time: start_date.strftime('%H:%M'),
        planned_end_date_date: end_date.to_date, planned_end_date_time: end_date.strftime('%H:%M'), visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:grouped_visibility], workspace_id: workspace_id)
    FactoryBot.create(:post, user: announcement.user, topic: announcement, body_html: Faker::Lorem.paragraph)
    FactoryBot.create(:item_access_mapping, item_id: announcement.id, accessible_id: add_requester_group(@account).id,
      accessible_type: Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:requester_group])
    FactoryBot.create(:item_access_mapping, item_id: announcement.id, accessible_id: Client::MSP_CLIENT_DISPLAY_ID,
      accessible_type: Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:workspace])
    announcement
  end

    def announcement_params(options = {})
      {}.tap do |params|
        params[:title] = options[:title] || Faker::Lorem.word
        params[:visible_from] = options[:visible_from] || 1.month.from_now.iso8601
        params[:visible_till] = options[:visible_till] || 2.months.from_now.iso8601
        params[:body_html] = options[:body_html] || Faker::Lorem.sentence
        params[:additional_emails] = options[:additional_emails] || [Faker::Internet.email, Faker::Internet.email]
        params[:visibility] = options[:visibility] || 'everyone'
        params[:workspace_id] = options[:workspace_id] if options.key?(:workspace_id)
        params[:group_ids] = options[:group_ids] if options[:group_ids]
        params[:department_ids] = options[:department_ids] if options[:department_ids]
        params[:visible_to_workspace_ids] = options[:visible_to_workspace_ids] if options[:visible_to_workspace_ids]
      end
    end

  private

  def calculate_dates(state)
    start_date = case state
                 when 'scheduled' then Time.zone.now + 1.day
                 when 'archived' then Time.zone.now - 2.days
                 else Time.zone.now
    end
    end_date = start_date + 1.day
    [start_date, end_date]
  end
end
