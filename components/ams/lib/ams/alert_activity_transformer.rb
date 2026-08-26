# frozen_string_literal: true

module Ams
  module AlertActivityTransformer
    private

    def alert_activity(activity)
      system_actor = Account.current.system_user_from_cache unless activity.dig(:actor, :type).eql?(AMS_ACTORS_TYPES[:user]) # doing this so that hyperlink is generated for SYSTEM actor
      actor = ams_actor_payload(system_actor ? system_actor.id : activity.dig(:actor, :id), activity.dig(:actor, :name))

      return parse_alert_rule_execution(activity) if alert_rule_execution?(activity)
      return parse_alert_automator_execution(activity) if alert_automator_execution?(activity)

      ams_activity(content: parse_alert_attach_detach(activity), actor: actor)
    end

    AMS_ACTORS_TYPES = {
      user: 1,
      system: 0,
      alert_rule: 2,
      freddy: 101,
      alert_automator: 20
    }.freeze

    ALERT_PAYLOAD_TYPES = %w[alert_update alert_destroy].freeze

    private_constant(:AMS_ACTORS_TYPES, :ALERT_PAYLOAD_TYPES)

    def alert_rule_execution?(activity)
      activity.dig(:actor, :type).eql?(AMS_ACTORS_TYPES[:alert_rule])
    end

    def alert_automator_execution?(activity)
      activity.dig(:actor, :type).eql?(AMS_ACTORS_TYPES[:alert_automator])
    end

    def alert_freddy?(activity)
      activity.dig(:actor, :type).eql?(AMS_ACTORS_TYPES[:freddy])
    end

    def parse_alert_automator_execution(activity)
      incident_create_wf = get_incident_create_wf(activity)
      alert_automator_link = generate_link({
                  type: :rule,
                  rule_type: Va::Config::ALERT_WORKFLOW,
                  id: incident_create_wf['id'],
                  name: incident_create_wf['name'],
                  workspace_id: incident_create_wf['workspace_id']
                })
      content = I18n.t('common_activities.system.workflow', rule_link: alert_automator_link, automation: incident_create_wf['properties']['current_event_name'])
      sub_contents = [parse_alert_attach_detach(activity)]
      system_actor = Account.current.system_user_from_cache

      ams_activity(content: content, actor: ams_actor_payload(system_actor.id, system_actor.name), sub_contents: sub_contents)
    end

    def parse_alert_rule_execution(activity)
      alert_rule_link = generate_link({
                  type: :alert_rule,
                  id: activity.dig(:actor, :id),
                  name: activity.dig(:actor, :name)
                })
      content = I18n.t('ticket_activities.alert_rule_execution', alert_rule_link: alert_rule_link)
      sub_contents = [parse_alert_attach_detach(activity)]
      system_actor = Account.current.system_user_from_cache

      ams_activity(content: content, actor: ams_actor_payload(system_actor.id, system_actor.name), sub_contents: sub_contents)
    end

    def parse_alert_attach_detach(activity)
      activity_changes = activity.dig(:content, :changes)
      activity_properties = activity.dig(:content, :properties)
      alert_link = generate_link({
                  type: :alert,
                  id: activity_properties.dig(:display_id),
                  name: activity_properties.dig(:subject)
                })
      action_type = (activity_changes.dig(:incident_id, 0).eql?(activity.dig(:object, :id)) ? 'detached' : 'attached')
      translation = alert_freddy?(activity) ? 'ticket_activities.alert_freddy_attached' : "ticket_activities.alert_#{action_type}"
      I18n.t(translation, alert_link: alert_link, resource: activity_properties.dig(:resource), severity: activity_properties.dig(:severity, :name))
    end

    def ams_activity(content:, actor:, sub_contents: [])
      {
        content: content,
        actor: actor
      }.tap do |ams_activity|
        ams_activity[:sub_contents] = sub_contents if sub_contents.present?
      end
    end

    def ams_actor_payload(id, actor_name)
      {
        id: id.to_i,
        name: actor_name
      }
    end

    def get_incident_create_wf(activity)
      activity.dig('content', 'system_changes').find { |sys_change| sys_change.dig('changes', 'incident_create') }
    end
  end
end
