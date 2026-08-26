# frozen_string_literal: true

module StatusPage
  module ActivityTransformer
    private

    STATUS_PAGE_PAYLOAD_TYPES = %w[sp_incident_create sp_incident_update sp_incident_destroy sp_incident_update_create sp_incident_update_update sp_incident_update_destroy].freeze
    STATUS_PAGE_STATUS_BY_ID = {1 => 'Operational', 10 => 'Degraded performance', 20 => 'Partial outage', 30 => 'Major outage'}.freeze
    STATUS_PAGE_INCIDENT_STATUS_BY_ID = {1 => 'Open', 2 => 'Resolved'}.freeze
    STATUS_PAGE_INCIDENT_URL = 'https://%{sp_domain}/incidents/%{sp_incident_display_id}'

    private_constant(:STATUS_PAGE_PAYLOAD_TYPES, :STATUS_PAGE_STATUS_BY_ID, :STATUS_PAGE_INCIDENT_STATUS_BY_ID, :STATUS_PAGE_INCIDENT_URL)

    def status_page_activity_transformer(activity)
      # For old payloads, that has actor type as 1 even for non-system users, we need to fetch the user from the database.
      # So we need to use the actual actor_id. The user name will be fetched from the user object in the database.
      # For old payloads that has actor type as 1 for system user, we check if the actor id is 0. If it is 0, we use the system_user_from_cache's id and name.
      # For new payloads,when actor type is 0 for user and 1 for system users and the users are user & system respectively, we can directly use the actor id and name from the payload.
      actor_id = activity.dig(:actor, :id).to_i
      actor_type = activity.dig(:actor, :type)
      system_actor = Account.current.system_user_from_cache

      actor = if actor_type == Enrichment::Constant::USER_TYPE || !actor_id.zero?
        user = User.find_by(id: actor_id)
        { id: actor_id, name: user.name }
        else
          { id: system_actor.id, name: system_actor.name }
      end

      safe_send(activity.dig(:payload_type), actor, activity)
    end

    def sp_incident_create(actor, activity)
      activity_properties = activity.dig(:content, :properties)
      activity_changes = activity.dig(:content, :changes)
      activity_associations = activity.dig(:content, :associations)
      sp_incident_link = generate_sp_incident_link(activity_properties.dig(:display_id), activity_properties.dig(:title), activity_associations.dig(:status_page))
      content = I18n.t('ticket_activities.status_page.sp_incident_create', sp_incident_title: sp_incident_link)

      sub_contents = []
      sub_contents.push(*generate_impacted_services(activity_changes[:sp_services])) if activity_changes[:sp_services]
      sub_contents << generate_incident_start_time(activity_properties[:started_at])
      {content: content, sub_contents: sub_contents, actor: actor}
    end

    def sp_incident_update(actor, activity)
      activity_properties = activity.dig(:content, :properties)
      activity_changes = activity.dig(:content, :changes)
      activity_associations = activity.dig(:content, :associations)
      sp_incident_link = generate_sp_incident_link(activity_properties.dig(:display_id), activity_properties.dig(:title), activity_associations.dig(:status_page))
      content = I18n.t('ticket_activities.status_page.sp_incident_update', sp_incident_title: sp_incident_link)

      sub_contents = []
      sub_contents.push(*generate_impacted_services(activity_changes[:sp_services])) if activity_changes[:sp_services]
      sub_contents << generate_incident_title(activity_properties[:title]) if activity_changes.dig(:title)
      sub_contents << generate_incident_description(activity_properties[:description]) if activity_changes.dig(:description)
      sub_contents << generate_incident_status(activity_properties[:status]) if activity_changes.dig(:status)
      sub_contents << generate_incident_start_time(activity_properties[:started_at]) if activity_changes.dig(:started_at)
      sub_contents << generate_incident_end_time(activity_properties[:ended_at]) if activity_changes.dig(:ended_at)
      {content: content, sub_contents: sub_contents, actor: actor}
    end

    def sp_incident_destroy(actor, activity)
      {content: I18n.t('ticket_activities.status_page.sp_incident_destroy'), actor: actor}
    end

    def sp_incident_update_create(actor, activity)
      activity_associations = activity.dig(:content, :associations)
      sp_incident_link = generate_sp_incident_link(activity_associations.dig(:sp_incident, :display_id), activity_associations.dig(:sp_incident, :title), activity_associations.dig(:status_page))
      {content: I18n.t('ticket_activities.status_page.sp_incident_update_create', sp_incident_title: sp_incident_link), actor: actor}
    end

    def sp_incident_update_update(actor, activity)
      activity_associations = activity.dig(:content, :associations)
      sp_incident_link = generate_sp_incident_link(activity_associations.dig(:sp_incident, :display_id), activity_associations.dig(:sp_incident, :title), activity_associations.dig(:status_page))
      {content: I18n.t('ticket_activities.status_page.sp_incident_update_update', sp_incident_title: sp_incident_link), actor: actor}
    end

    def sp_incident_update_destroy(actor, activity)
      activity_associations = activity.dig(:content, :associations)
      sp_incident_link = generate_sp_incident_link(activity_associations.dig(:sp_incident, :display_id), activity_associations.dig(:sp_incident, :title), activity_associations.dig(:status_page))
      {content: I18n.t('ticket_activities.status_page.sp_incident_update_destroy', sp_incident_title: sp_incident_link), actor: actor}
    end

    def generate_impacted_services(changes)
      sp_services_changes = []
      generate_impacted_services_changes(sp_services_changes, changes[:added], :added) if changes[:added]
      generate_impacted_services_changes(sp_services_changes, changes[:updated], :updated) if changes[:updated]
      generate_impacted_services_changes(sp_services_changes, changes[:removed], :removed) if changes[:removed]
      sp_services_changes
    end

    def generate_impacted_services_changes(sp_services_changes, sp_services, action)
      sp_services_by_status = sp_services.each_with_object(Hash.new { |h, k| h[k] = [] }) do |sp_service, hash|
        hash[sp_service[:status]] << sp_service[:display_name]
      end

      sp_services_by_status.each do |status, services|
        sp_services_changes << I18n.t("ticket_activities.status_page.sp_incident.sub_content.service_#{action}", sp_service_names: bold_tag(services.join(', ')), sp_service_status: bold_tag(STATUS_PAGE_STATUS_BY_ID[status]))
      end
    end

    def generate_incident_start_time(sp_incident_started_at)
      sp_incident_start_time = account_format_date_in_user_time_zone(sp_incident_started_at, { include_year: true })
      I18n.t('ticket_activities.status_page.sp_incident.sub_content.start_time', sp_incident_started_at: bold_tag(sp_incident_start_time))
    end

    def generate_incident_end_time(sp_incident_ended_at)
      sp_incident_end_time = account_format_date_in_user_time_zone(sp_incident_ended_at, { include_year: true })
      I18n.t('ticket_activities.status_page.sp_incident.sub_content.end_time', sp_incident_ended_at: bold_tag(sp_incident_end_time))
    end

    def generate_incident_title(sp_incident_title)
      I18n.t('ticket_activities.status_page.sp_incident.sub_content.title', sp_incident_title: sp_incident_title)
    end

    def generate_incident_description(sp_incident_description)
      I18n.t('ticket_activities.status_page.sp_incident.sub_content.description', sp_incident_description: sp_incident_description)
    end

    def generate_incident_status(sp_incident_status)
      I18n.t('ticket_activities.status_page.sp_incident.sub_content.status', sp_incident_status: bold_tag(STATUS_PAGE_INCIDENT_STATUS_BY_ID[sp_incident_status]))
    end

    def generate_sp_incident_link(sp_incident_display_id, sp_incident_title, sp_association)
      sp_domain = status_page_domain(sp_association)
      return sp_incident_title unless sp_domain

      generate_link(
        type: :sp_incident,
        sp_incident_title: sp_incident_title,
        url: format(STATUS_PAGE_INCIDENT_URL, sp_domain: sp_domain, sp_incident_display_id: sp_incident_display_id)
      )
    end

    def status_page_domain(sp_association)
      context = Account.current.workspaces_from_cache_by_display_ids[sp_association[:workspace_id]]
      status_page_config = Config.status_page_config(context) if context
      return unless status_page_config

      status_page = status_page_config[:status_pages].find { |config| config[:id] == sp_association[:id] }
      status_page&.dig(:custom_domain) || status_page&.dig(:domain)
    end
  end
end
