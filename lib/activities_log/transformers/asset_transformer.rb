# rubocop:disable ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/MethodLength, Metrics/AbcSize, Style/FrozenStringLiteralComment
module ActivitiesLog
  module Transformers
    class AssetTransformer < ActivitiesLog::Transformers::ActivityTransformer
      include DateTimeFormatter
      include ActivitiesLog::Transformers::Modules::CmdbRelationship
      include ActivitiesLog::Transformers::Modules::CmdbApplicationInstallation
      include ActivitiesLog::Transformers::ActivityTransformerHelper

  def transform
    unless @response['data'].blank?
      @start_token = @response['links'].blank? ? '' : extract_start_token(@response['links'][0]['href'])
      @response = @response['data']
    end
    parsed_activities = []
    @response.each do |activity|
      begin
        activity = activity.with_indifferent_access
        if activity[:actor][:type] == USER_TYPE || activity[:actor][:type] == DISCOVERY_TYPE
          parsed_activity = {
            actor: {
            id: activity[:actor][:id].to_i,
            name: activity[:content][:actor_name]
            }
          }
          parsed_activity[:system_executed] = true if activity[:actor][:name] == 'System' || activity[:actor][:type] == DISCOVERY_TYPE
        else
          parsed_activity = {
            actor: {
              id: activity[:actor][:id].to_i,
              name: 'System'
            },
            system_executed: true
          }
        end
        action_words = activity[:action].split('_')
        operation = action_words.delete_at(-1)
        method_name = action_words.join('_')
        if activity[:actor][:type].eql?(Enrichment::Constant::AUTOMATION_NAME_BY_TYPES.invert['Asset Workflow'])
          activity[:content][:system_changes].each do |a|
            result = system_changes(operation, a)
            push_activities(parsed_activities, parsed_activity.dup, activity, result)
          end
        else
          result = send(method_name, operation, activity)
          push_activities(parsed_activities, parsed_activity, activity, result) if result[:content].present?
        end
      rescue => e
        NewRelic::Agent.notice_error(e)
      end
    end
    if parsed_activities.present? && @response.present?
      parsed_activities.last[:before_time] = @params_obj[:before]
      parsed_activities.last[:start_token] = @start_token
    elsif parsed_activities.blank? && @start_token.present?
      parsed_activities << {before_time: @params_obj[:before], start_token: @start_token}
    end
    parsed_activities
  end

  def push_activities(parsed_activities, parsed_activity, activity, result)
    parsed_activity[:content] = result[:content]
    parsed_activity[:sub_contents] = result[:sub_content] if result[:sub_content]
    parsed_activity[:timestamp] = Time.at(activity[:timestamp] / (1000)).utc
    parsed_activity[:created_at] = formated_date(Time.at(activity[:timestamp] / (1000)).in_time_zone(User.current.time_zone), { include_year: 'true'})
    parsed_activities.push(parsed_activity)
  end

  def system_changes(operation, activity)
    result = {}
    sub_contents = []
    content = get_system_workflow_content(activity)
    return generate_webhook_v2_activity(activity, result) if activity[:webhook_v2_properties].present? # needs checking
    default_field_content = transform_default_field_system_changes(activity)
    sub_contents << "set #{default_field_content.to_sentence}" if default_field_content.present?
    activity[:changes].each do |key, value|
      key = key.to_sym
      case key
      when :send_email_to
          activity[:changes][key].each.with_index(1) do |email_change, action_number|
            Workflow::BaseSendEmailTransformer.email_options.each do |email_type|
              email_data = email_type.eql?(:email_to) ? email_change : email_change.fetch(email_type, {})
              if email_data.dig(:users).present?
                members = email_data[:users].map { |member| generate_link({ type: :user, id: member[:id], name: member[:name] }) }.join(', ')
                sub_contents << I18n.t("common_activities.system_changes.send_#{email_type}",  members: members )
              end
              if email_data.dig(:external_emails).present?
                bold_emails = email_data.dig(:external_emails).map { |email| bold_tag(email) }
                sub_contents << I18n.t("common_activities.system_changes.send_#{email_type}", members: bold_emails.to_sentence )
              end
              if email_data.dig(:agent_groups).present?
                agent_groups = email_data[:agent_groups].map { |group| generate_link({ type: :group, id: group[:id], name: group[:name], workspace_id: group[:workspace_id] }) }.join(', ')
                sub_contents << I18n.t("common_activities.system_changes.send_#{email_type}_ag_group",  groups: agent_groups )
              end
            end
            sub_contents.push("") if action_number != activity[:changes][key].length
          end
      when :send_email_to_agent, :send_email_to_group, :send_email_to_requester
        collection = activity[:changes][key].map do |property|
          generate_link({ type: ((key == :send_email_to_group) ? :group : :user ), id: property[:id], name: property[:name] })
        end
        translation_key = (
          if (key == :send_email_to_group)
            'send_email_to_managed_by_group'
          else
            (key == :send_email_to_agent) ? 'send_email_to_managed_by' : 'send_email_to_used_by'
          end)
        sub_contents << I18n.t("common_activities.system_changes.#{translation_key}",  collection: collection.join(', ') )
      when :trigger_webhook
        sub_contents << I18n.t("common_activities.system_changes.trigger_webhook")
      when :orchestration
				status = value[:status] ? "success" : "failure"
				sub_contents <<  I18n.t("ticket_activities.system.orchestration_#{status}", app_name: value[:app_name], app_action: value[:app_action])
			when :webrequest, :timer
				status = value[:status] ? "success" : "failure"
        activity_key = "ticket_activities.system.#{key}_#{status}"
        node_name = formated_date(value[:node_name].in_time_zone(User.current.time_zone), {include_year: true}) if key == :timer
				sub_contents << ((key == :timer) ? I18n.t(activity_key, node_name: node_name, reason: value[:reason]) : I18n.t(activity_key, node_name: value[:node_name]))
			when :expression
				sub_contents.concat(transform_exp_activities(value))
      when :disable_asset_discovery
        sub_contents << I18n.t('asset_activities.disable_discovery')
      when :remove_software_associations
        sub_contents << "removed software associations from the asset"
      when :type_fields
        asset_type_fields = []
        activity[:changes][key.to_s].each do |hsh|
          value = hsh[:value]
          field_name = hsh[:name].split('_')
          field_name.pop
          field_name = field_name.join(' ')
          field_record = Cmdb::CiTypeField.find_by(name: "#{hsh[:name]}")
          field_name = field_record&.label if field_name.blank? # checking in db for special character labels, since payload doesn't contain them
          field_label = field_record&.label || field_name
          is_date = field_record&.col_type.eql?('date')
          transform_type_fields(asset_type_fields, field_name, field_label, value, is_date)
        end
        sub_contents << "set #{asset_type_fields.to_sentence}"
      else
      end
    end
    sub_contents << I18n.t('common_activities.system.workflow_ends')
    result[:content] = content
    result[:sub_content] = sub_contents
    result
  end

  def generate_webhook_v2_activity(activity, result)
    rule_link ||= generate_link({type: :rule, rule_type: 19,
                                 id: activity[:id],
                                 name: activity[:name],
                                 workspace_id: activity[:workspace_id]
                                })
    webhook_result = activity.dig(:webhook_v2_properties, :webhook_result)
    attempt_no = activity.dig(:webhook_v2_properties, :attempt_no)
    result_key = "common_activities.system.result_#{webhook_result}"
    if webhook_result.eql?(Webhook::RESULT_FAILURE) && attempt_no != 0
      result[:content] = I18n.t(
        'common_activities.system.workflow_webhook_failure',
        rule_link: rule_link, retry_interval: activity.dig(:webhook_v2_properties, :webhook_retry_interval),
        action_node_name: activity.dig(:webhook_v2_properties, :action_node_label),
        webhook_result: I18n.t(result_key),
        attempt_no: attempt_no
      )
    else
      result[:content] = I18n.t(
        'common_activities.system.workflow_webhook_success',
        rule_link: rule_link, retry_interval: activity.dig(:webhook_v2_properties, :webhook_retry_interval),
        action_node_name: activity.dig(:webhook_v2_properties, :action_node_label),
        webhook_result: I18n.t(result_key)
      )
    end
    result
  end

  def get_system_workflow_content(activity)
    rule_link = generate_link({ type: :rule, rule_type: Va::Config::ASSET_WORKFLOW, id: activity[:id], name: activity[:name], workspace_id: activity[:workspace_id] })
    content = I18n.t('common_activities.system.workflow',  rule_link: rule_link, automation: activity[:properties][:current_event_name] )
    content
  end

  def transform_default_field_system_changes(activity)
    default_field_content = []
    asset_fields_wrapper = Asset::FieldsWrapper.new
    activity[:changes].each do |key, value|
      case
      when asset_fields_wrapper.hyperlink_activity_names.include?(key)
        field = key.to_s.gsub('_id', '').to_sym
        link = value[:name].eql?(NONE) ? bold_tag(value[:name]) : generate_link({
          type: field,
          name: value[:name],
          id: value[:id]
        })
        title = if key.eql?('department_id')
                  msp_enabled? ? 'Company' : 'Department'
                else
                  asset_fields_wrapper.hyperlink_name_label_mapping[key]
                end
        default_field_content << "#{title} as #{link}"
      when asset_fields_wrapper.activity_date_only_field_names.include?(key)
        date = formated_date(Date.parse(value[:value]), {format: :short_day_separated, include_year: 'true', translate: true})
        default_field_content << "#{key.to_s.titleize} as #{bold_tag(date)}"
      when asset_fields_wrapper.activity_date_time_field_names.include?(key)
        date = formated_date(DateTime.parse(value[:value]).in_time_zone(User.current.time_zone), {include_year: 'true'})
        default_field_content << "#{key.to_s.titleize} as #{bold_tag(date)}"
      when key.eql?('workspace_id')
        workspace_name = Account.current.workspaces.where(display_id: value[:value]).pluck(:name).first
        default_field_content << "#{key.to_s.titleize} as #{bold_tag(workspace_name.presence || value[:value])}"
      when key.eql?('impact')
        default_field_content << "#{key.to_s.titleize} as #{bold_tag(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[value[:value].to_i].titleize)}"
      else
      end
    end
    default_field_content
  end

  def transform_default_fields(activity, default_fields, modified_default_fields)
    activity_changes = activity[:content][:changes]
    if activity_changes.key?(:workspace_id) # leaving workspace changes alone as such because workspace name is not sent to central
      workspace_name = Account.current.workspaces.find_by(display_id: activity_changes[:workspace_id].last)&.name
      default_fields << "Workspace as #{ bold_tag(workspace_name) }"
    end
    asset_fields_wrapper = Asset::FieldsWrapper.new
    activity_changes.each do |key, value|
      case
      when asset_fields_wrapper.hyperlink_activity_keys.include?(key)
        entity_id = key.to_s.gsub('_name', '_id')
        if activity_changes[key].last.nil?
          link = bold_tag(NONE)
        else
          entity = key.to_s.gsub('_name', '').to_sym
          link = activity_changes[entity_id]&.last.nil? ? bold_tag(activity_changes[key].last) : generate_link({
            type: entity,
            name: activity_changes[key].last,
            id: activity_changes[entity_id].last
          })
        end
        title = entity.eql?(:department) ? msp_enabled? ? 'Company' : 'Department' : asset_fields_wrapper.hyperlink_name_label_mapping[entity_id]
        default_fields << "#{title} as #{link}"
      when key.eql?('description')
        modified_default_fields << key.to_s.titleize
      when key.eql?('asset_tag')
        if activity_changes[key].last.present?
          default_fields << "#{key.to_s.titleize} as #{bold_tag(activity_changes[key].last)}"
        else
          default_fields << "#{key.to_s.titleize} as #{bold_tag(NONE)}"
        end
      when asset_fields_wrapper.activity_date_only_field_names.include?(key)
        date = activity_changes[key].last
        value = date.present? ? formated_date(Date.parse(date), {format: :short_day_separated, include_year: 'true', translate: true}) : NONE
        default_fields << "#{key.to_s.titleize} as #{bold_tag(value)}"
      when asset_fields_wrapper.activity_date_time_field_names.include?(key)
        date = activity_changes[key].last
        date.present? ? value = formated_date(DateTime.parse(date).in_time_zone(User.current.time_zone), {include_year: 'true'}) : value = NONE
        default_fields << "#{key.to_s.titleize} as #{bold_tag(value)}"
      when key.eql?('impact')
        default_fields << "#{key.to_s.titleize} as #{bold_tag(Cmdb::ConfigItem::BUSINESS_IMPACT_OPTIONS_BY_KEY[activity_changes[key].last].titleize)}"
      when key.eql?('ci_type_id')
        ci_type = Cmdb::CiType.find_by(id: activity_changes[key].last)&.label
        default_fields << "Asset Type as #{bold_tag(ci_type.presence || activity_changes[key].last)}"
      else
      end
    end
  end

  def config_item(operation, activity)
    sub_contents = []
    activity_changes = activity[:content][:changes]
    content = (operation.to_sym == :create) ? (handle_config_item_create_content(activity_changes)) : ('')
    result = {}
    default_fields = []
    custom_fields = []
    asset_type_fields = []
    modified_default_fields = []
    transform_default_fields(activity, default_fields, modified_default_fields)
    activity_changes.each do |key, value|
      key = key.to_sym
      case key
        when :usage_type
          default_fields << "#{key.to_s.titleize} as #{bold_tag(Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS_BY_KEY[activity_changes[key].last].titleize)}"
        when :salvage
          if activity_changes[key].last.nil?
            asset_type_fields << "#{key.to_s.titleize} as #{bold_tag(NONE)}"
          else
            asset_type_fields << "#{key.to_s.titleize} as #{bold_tag(activity_changes[key].last)}"
          end
        when :name
          name_link = generate_link({
             type: :asset,
             name: activity_changes[:name].last,
             id: activity[:object][:id]
          })
          modified_default_fields << "#{key.to_s.titleize} as #{name_link}"
        when :depreciation_id
          depreciation_id = activity_changes[key].last
          if depreciation_id.nil?
            asset_type_fields << "#{key.to_s.split('_')[0].titleize} as #{bold_tag(NONE)}"
          else
            depreciation_name = Cmdb::Finance::Depreciation.where(id: depreciation_id).pluck(:name).join
            asset_type_fields << "#{key.to_s.split('_')[0].titleize} as #{bold_tag(depreciation_name)}"
          end
        when :is_discovery_enabled
          if activity_changes[key].last
            sub_contents << I18n.t('asset_activities.enable_discovery')
          else
            sub_contents << I18n.t('asset_activities.disable_discovery')
          end
        when :deleted
          if activity_changes[key].last
            content << 'moved asset to trash'
          else
            content << 'restored asset from trash'
            content.concat(' with') if activity[:content][:actor_name].eql?('Device42') && (default_fields.present? || activity_changes[:type_fields].present?)
          end
        when :software_asset
          if activity_changes[key].key?(:associated)
            software_link = generate_link({
                                            type: :asset,
                                            name: activity_changes[key][:associated][:name],
                                            id: activity_changes[key][:associated][:id]
                                          })
            sub_contents << "associated the Asset #{software_link}"
          elsif activity_changes[key].key?(:dissociated)
            software_link = generate_link({
                                            type: :asset,
                                            name: activity_changes[key][:dissociated][:name],
                                            id: activity_changes[key][:dissociated][:id]
                                          })
            sub_contents << "dissociated the Asset #{software_link}"
          else
            software_link = generate_link({
                                            type: :asset,
                                            name: activity_changes[key][:deleted][:name],
                                            id: activity_changes[key][:deleted][:id]
                                          })
            sub_contents << "deleted the associated Asset #{software_link}"
          end
        when :tickets, :problems, :changes, :releases
          type = key.to_s.singularize
          if activity_changes[key].key?(:added)
            link = generate_link({
              type: type.to_sym,
              name: activity_changes[key][:added][:subject],
              id: activity_changes[key][:added][:id]
            })
            sub_contents << "associated the #{type} #{link}"
          else
            link = generate_link({
              type: type.to_sym,
              name: activity_changes[key][:removed][:subject],
              id: activity_changes[key][:removed][:id]
            })
            sub_contents << "dissociated the #{type} #{link}"
          end
        when :freshrelease_properties
          fr_item_link = generate_link({
                                           type: :freshrelease,
                                           name: CGI.escapeHTML(value[:name]),
                                           url: value[:url],
                                       })
          if value[:action] == 'attached'
            sub_contents << ( value[:fr_item_type].eql?('issue') ? I18n.t('change_activities.associated_freshrelease_task', module_link: fr_item_link) :
                                         I18n.t('change_activities.associated_freshrelease_project', module_link: fr_item_link) )
          else
            sub_contents << ( value[:fr_item_type].eql?('issue') ? I18n.t('change_activities.dissociated_freshrelease_task', module_link: fr_item_link) :
                                         I18n.t('change_activities.dissociated_freshrelease_project', module_link: fr_item_link) )
          end
        when :type_fields
          type_field_changes = activity_changes[:type_fields].except(*Cmdb::CmdbConstants::ACTIVITY_REPORTS_FIELDS_TYPE_BY_NAME.keys)
          type_field_changes.each do |type_field_name, value|
            value = type_field_changes[type_field_name].last[-1]
            field_name = type_field_name.split('_')
            field_name.pop
            field_name = field_name.join(' ')
            field_record = Cmdb::CiTypeField.find_by(name: "#{type_field_name}")
            field_name = field_record&.label if field_name.blank? # checking in db for special character labels, since payload doesn't contain them
            field_label = field_record&.label || field_name
            is_date = field_record&.col_type.eql?('date')
            transform_type_fields(asset_type_fields, field_name, field_label, value, is_date)
          end
        else
      end
    end
    if default_fields.present?
      content.blank? ? (content = " set #{default_fields.to_sentence}") : content.concat(" #{default_fields.to_sentence}")
    end

    other_field = sub_contents.blank? ? nil : sub_contents.shift

    if other_field.present?
      content.blank? ? content = " #{other_field}" : content.concat(" #{other_field}")
    end

    if modified_default_fields.present?
      if default_fields.present? || content.present?
        sub_contents.insert(0, "Modified #{modified_default_fields.to_sentence}")
      else
        text = " modified #{modified_default_fields.to_sentence}"
        content ||= ''
        content.concat(text)
      end
    end

    if custom_fields.present?
      default_fields.blank? ? (content.blank? ? (content = " set #{custom_fields.to_sentence}") : content.concat(" #{custom_fields.to_sentence}")) : sub_contents.push("Set #{custom_fields.to_sentence}")
    end

    if asset_type_fields.present?
      if default_fields.blank? && custom_fields.blank? && modified_default_fields.blank?
        content.blank? ? content = " set #{asset_type_fields.to_sentence}" : content.concat(" #{asset_type_fields.to_sentence}")
      else
        sub_contents.push("Set #{asset_type_fields.to_sentence}")
      end
    end
    result[:content] = content
    result[:sub_content] = sub_contents if sub_contents.present?
    result
  end

      def transform_type_fields(asset_type_fields, field_name, field_label, value, is_date)
        case field_name
        when 'product'
          product_name = Itil::Product.find_by(id: value)&.name
          if product_name.blank?
            product_link = bold_tag(value)
          else
            product_link = generate_link({
              type: :product,
              name: product_name,
              id: value
            })
          end
          asset_type_fields << "#{field_name.titleize} as #{product_link}"
        when 'vendor'
          vendor_name = Itil::Vendor.find_by(id: value)&.name
          if vendor_name.blank?
            vendor_link = bold_tag(value)
          else
            vendor_link = generate_link({
              type: :vendor,
              name: vendor_name,
              id: value
            })
          end
          asset_type_fields << "#{field_name.titleize} as #{vendor_link}"
        when 'asset state'
          state = Cmdb::CiTypeFieldValues.find_by(state_id: value)
          asset_state = state.present? ? Cmdb::CiTypeFieldValues.translate_state_name(state, Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES) : value
          asset_type_fields << "#{field_name.titleize} as #{bold_tag(asset_state)}"
        when 'domain'
          domain_name = Itil::Domain.find_by(id: value)&.name
          domain_name.blank? ? asset_type_fields << "#{field_name.titleize} as #{bold_tag(value)}" : asset_type_fields << "#{field_name.titleize} as #{bold_tag(domain_name)}"
        when 'acquisition date', 'last audit date', 'warranty expiry date', 'cloud last audit date', 'created', 'free space checked on'
          (field_name == 'cloud last audit date') ? (field_name = 'last audit date') : field_name
          value.present? ? date = formated_date(DateTime.parse(value).in_time_zone(User.current.time_zone), {include_year: 'true'}) : date = NONE
          asset_type_fields << "#{field_name.titleize} as #{bold_tag(date)}"
        when 'warranty'
          value.blank? ? asset_type_fields << "#{field_name.titleize} as #{bold_tag(NONE)}" : asset_type_fields << "#{field_name.titleize} as #{bold_tag(value)} month(s)"
        when 'aws region'
          region_name = Itil::AwsConstants::REGION_NAMES_BY_ID[value]
          region_name.blank? ? asset_type_fields << "Region as #{bold_tag(NONE)}" : asset_type_fields << "#{field_name.titleize} as #{bold_tag(region_name)}"
        when 'aws account'
          account_name = Integrations::CloudService.find_by(id: value)&.name
          account_name.blank? ? asset_type_fields << "Account as #{bold_tag(NONE)}" : asset_type_fields << "Account as #{bold_tag(account_name)}"
        when 'ami id', 'cpu core count', 'imei number', 'ip address', 'mac address', 'os', 'os service pack', 'os version', 'nic count', 'uuid'
          field_name = field_name.split(' ')
          captial_word = field_name.shift
          value.blank? ? asset_type_fields << "#{captial_word.upcase} #{field_name.join(' ').titleize} as #{bold_tag(NONE)}" : asset_type_fields << "#{captial_word.upcase} #{field_name.join(' ').titleize} as #{bold_tag(value)}"
        when 'sla'
          value.blank? ? asset_type_fields << "SLA(Availability in %) as #{bold_tag(NONE)}" : asset_type_fields << "SLA(Availability in %) as #{bold_tag(value)}"
        when 'system oid', 'public ip', 'public dns', 'private ip', 'private dns'
          field_name = field_name.split(' ')
          capital_word = field_name.pop
          value.blank? ? asset_type_fields << "#{field_name.join(' ').titleize} #{capital_word.upcase} as #{bold_tag(NONE)}" : asset_type_fields << "#{field_name.join(' ').titleize} #{capital_word.upcase} as #{bold_tag(value)}"
        when 'cpu speed'
          value.blank? ? asset_type_fields << "CPU Speed(Ghz) as #{bold_tag(NONE)}" : asset_type_fields << "CPU Speed(GHz) as #{bold_tag(value)}"
        when 'disk space', 'free space', 'memory'
          value.blank? ? asset_type_fields << "#{field_name.titleize}(GB) as #{bold_tag(NONE)}" : asset_type_fields << "#{field_name.titleize}(GB) as #{bold_tag(value)}"
        when 'computer ip address'
          value.blank? ? asset_type_fields << "IP Address as #{bold_tag(NONE)}" : asset_type_fields << "IP Address as #{bold_tag(value)}"
        when 'health'
          key = value.blank? ? Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE[:operational] : Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS.key(value)
          asset_type_fields << "Health as #{bold_tag(I18n.t("ci_type_fields.health.#{key}"))}"
        else
          value = formated_date(DateTime.parse(value).in_time_zone(User.current.time_zone), {include_year: 'true'}) if is_date && is_valid_date?(value)
          value.nil? ? asset_type_fields << "#{field_label.to_s.titleize} as #{bold_tag(NONE)}" : asset_type_fields << "#{field_label.to_s.titleize} as #{bold_tag(value)}"
        end
      end

  def handle_config_item_create_content(activity_changes)
    content = 'created the asset'
    if activity_changes.key?(:name)
      display_name_link = generate_link({
        type: :asset,
        name: activity_changes[:name].last,
        id: activity_changes[:display_id].last
      })
      content << " #{display_name_link}"
      activity_changes.delete(:name)
    end
    content.concat(' with') if (activity_changes.keys - Cmdb::CmdbHelper::DEFAULT_CREATE_CHANGE_KEYS).present?
    content
  end

  def bold_tag(content) # overridden method
    content = CGI.escapeHTML(content) if content.is_a?(String)
    "<b>#{content}</b>"
  end
  end
  end
end
# rubocop:enable ClassLength, Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity, Metrics/AbcSize, Metrics/MethodLength, Style/FrozenStringLiteralComment
