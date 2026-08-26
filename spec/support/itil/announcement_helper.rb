module Itil::AnnouncementHelper

	def announcement_forum
		@account ||= create_test_account

		@account.forums.find_by(name: 'Announcements') || FactoryBot.create(:forum, name: 'Announcements')
	end

	def generate_announcements(count, posts_count, options = {})
		announcements = []
		count.times do
      workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
      announcement = FactoryBot.create(:announcement, workspace_id: workspace_id)
      announcement.additional_config = options[:additional_config] if options[:additional_config]
			posts_count.times do 
				FactoryBot.create(:post, :user => announcement.user, :topic => announcement, :body_html => Faker::Lorem.paragraph)
			end
			announcements << announcement
		end
		count > 1 ? announcements : announcements.first
	end

	def generate_announcements_with_grouped_visibility(count = 1, options = {})
		announcements = []
		count.times do
      workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
			announcement = FactoryBot.create(:announcement, planned_end_date: (Time.zone.now + 1.day), visibility: Itil::Announcement::VISIBILITY_BY_SYMBOL[:grouped_visibility], workspace_id: workspace_id)
			FactoryBot.create(:post, :user => announcement.user, :topic => announcement, :body_html => Faker::Lorem.paragraph)
			FactoryBot.create(:item_access_mapping, :item_id => announcement.id, :accessible_id => add_requester_group(@account).id, 
				:accessible_type => Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:requester_group])
			FactoryBot.create(:item_access_mapping, :item_id => announcement.id, :accessible_id => create_itil_department.id, 
				:accessible_type => Itil::ItemAccessMapping::ACCESSIBLE_VALUE_BY_SYMBOL[:itil_department])
			announcements << announcement
		end
    	count > 1 ? announcements : announcements.first
	end

  def create_announcement_with_group_visibility(agent_group_ids: nil, requester_group_ids: nil, department_ids: nil, grouped_visibility_options: nil, visible_to_workspace_ids: nil)
    announcement = generate_announcements(1, 1)
    announcement.visibility = Itil::Announcement::VISIBILITY_BY_SYMBOL[:grouped_visibility]
    announcement.agent_group_accessibles = agent_group_ids if agent_group_ids
    announcement.group_accessibles = requester_group_ids if requester_group_ids
    announcement.department_accessibles = department_ids if department_ids
    announcement.workspace_accessibles = visible_to_workspace_ids if visible_to_workspace_ids
    announcement.grouped_visibility_options = grouped_visibility_options if grouped_visibility_options
    announcement.save
    announcement
  end

	def support_announcements_scoper(user=nil)
		current_account.itil_announcements.active_announcements.visible_to(user)
	end

  def collect_groups_and_depts
    groups_departments = []
    req_groups = Itil::RequesterGroup.get_requester_groups(@account).map { |g| ["rg_#{g[0]}", g[1]] }
    groups_departments << [I18n.t('itil.requester_groups.requester_group'), req_groups]
    depts = Itil::Department.get_departments(@account).map { |d| ["d_#{d[0]}", d[1]] }
    groups_departments << [msp_content_change('itil.departments.title'), depts]
    groups_departments
  end

  def collect_groups_and_depts_with_key_value
    groups_departments = []
    requester_groups = Itil::RequesterGroup.get_requester_groups(@account).map { |g| { id: "rg_#{g[0]}", value: g[1] } }
    departments = Itil::Department.get_departments(@account).map { |d| { id: "d_#{d[0]}", value: d[1] } }
    groups_departments << { groupName: I18n.t('itil.requester_groups.requester_group'), options: requester_groups } unless requester_groups.blank?
    groups_departments << { groupName: msp_content_change('itil.departments.title'), options: departments } unless departments.blank?
    groups_departments
  end

  def collect_groups_and_depts_autocomplete(search_term)
    deps = @account.departments.select('id, name').where("name like ?", "%#{search_term}%").limit(30)
    departments = deps.map { |i| { id: "d_#{i.id}", value: i.name } }
    rgs = @account.requester_groups.select('id, name').where("name like ?", "%#{search_term}%").limit(30)
    requester_groups = rgs.map { |i| { id: "rg_#{i.id}", value: i.name } }
    results = []
    results.push({ groupName: I18n.t('itil.requester_groups.requester_group'), options: requester_groups }) unless requester_groups.blank?
    results.push({ groupName: msp_content_change('itil.departments.title'), options: departments }) unless departments.blank?
    { results: results }
  end

  def msp_content_change(content, ele = {})
    msp_enabled? ? I18n.t("#{content}_msp", **ele) : I18n.t(content, **ele)
  end

  def msp_enabled?
    defined?(@is_msp) ? @is_msp : @is_msp = @account.features_included?(:msp_plugin)
  end
end
