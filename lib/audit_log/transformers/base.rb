# frozen_string_literal: true
require_relative 'entity_name_helper'
class AuditLog::Transformers::Base
  include DateTimeFormatter
  include ::AuditLog::Transformers::EntityNameHelper

  def initialize(entry, options = {})
    @entry = entry || {}
    @action = entry[:action]
    @actor = entry[:actor]
    @workspace_logo = options[:workspace_logo] || {}
    @workspace_id = entry.dig(:content, :properties, :workspace_display_id) || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    @freshworks_agent_ids = options[:freshworks_agent_ids] || []
  end

  def transform
    content = @entry[:content] || {}
    properties = content[:properties] || {}
    description_changes = transform_description
    return if description_changes.blank?
    data = {
      time: formated_date(Time.zone.at(@entry[:timestamp].to_i / 1000.0), {include_year: true}),
      actor_type: @entry[:actor][:type].to_i,
      actor_id: @entry[:actor][:id],
      actor_name: fill_system(@actor[:id], properties, true),
      object_type: object_type(content),
      object_id: audit_object_id,
      action: action_name,
      ip_address: ip_address(properties),
      changes: description_changes,
      object_name: object_name(properties),
      color_flag: get_color,
      workspace: workspace_obj(properties),
      object_user_id:  object_current_id,
      object_state: object_current_state,
      object_display_id: display_id,
      is_object_linkable: object_linkable?,
      freshworks_support_label: freshworks_support_label
    }
    data.merge!({ ori_actor_id: @actor[:original_user_id], ori_actor_name: @actor[:original_user_name]}) if append_original_user_info
    return data
  end

  def get_doc_template_name(template_id)
    if template_id.nil?
      AuditLog::Transformers::TransformerConstants::NONE
    else
      doc_template = ::Account.current.document_templates.find_by(id: template_id)
      doc_template.nil? ? I18n.t("audit_log.jolt_common.description.deleted_template") : doc_template.name
    end
  end

  private

  def audit_object_id
    @entry.dig(:content, :properties, :id)
  end

  def audit_time
    formated_date(Time.zone.at(@entry[:timestamp].to_i / 1000.0), {include_year: true})
  end

  def display_id
    @entry.dig(:content, :properties, :display_id)
  end

  def get_color
    return 'delete' if action.eql? 'destroy'.freeze
    action
  end

  def fill_system(val,properties,user_val)
    modified_by_system?(val) ? I18n.t('audit_log.transformer.system') : (user_val && @actor) ? @actor[:name] : val
  end

  def modified_by_system?(val)
    val.to_i.eql?(0)
  end

  def ip_address(properties)
    fill_system(properties[:ip_address],properties,false)
  end

  def object_type(content)
    content[:type]
  end

  def object_name(properties)
    properties[:name]
  end

  def object_linkable?
    true
  end

  def action_name
    I18n.t("audit_log.transformer.action_type.#{action}")
  end

  def get_workspace_logo_from_memcache(workspace_id)
    return { ws_logo_meta: @workspace_logo[workspace_id] } if @workspace_logo[workspace_id].present?
    workspace_logo_url = begin
      key = MemcacheKeys.multi_key(:workspace_logo, workspace_id, Account.current.id)
      MemcacheKeys.fetch(key, Workspace::WORKSPACE_LOGO_EXPIRY) do
        workspace = Account.current.workspaces.find_by(display_id: workspace_id)
        return nil if workspace.nil?
        if workspace.workspace_logo.blank?
          { ws_logo_meta: { logo_icon: workspace.logo_icon, logo_id: workspace.logo_id } }
        else
          { ws_logo_meta: { content_path: workspace.workspace_logo.content.path(:original), bucket_name: workspace.workspace_logo.content.bucket_name,
                            logo_icon: workspace.logo_icon, logo_id: workspace.logo_id } }
        end
      end
    end
    return unless workspace_logo_url
    @workspace_logo[workspace_id] = {
      workspace_logo: CloudAdapter::Storage.url_for(workspace_logo_url.dig(:ws_logo_meta, :content_path), workspace_logo_url.dig(:ws_logo_meta, :bucket_name), expires_in: Workspace::WORKSPACE_LOGO_EXPIRY, secure: true),
      logo_icon: workspace_logo_url.dig(:ws_logo_meta, :logo_icon),
      logo_id: workspace_logo_url.dig(:ws_logo_meta, :logo_id)
    }
    { ws_logo_meta: @workspace_logo[workspace_id] }
  end

  def workspace_obj(properties)
    id = get_workspace_id(properties)
    logo, logo_id, logo_icon = workspace_logo(properties, id)
    { workspace_id: id, workspace_name: workspace_name(properties), workspace_logo: logo.presence, logo_id: logo_id.presence, logo_icon: logo_icon.presence }
  end

  def get_workspace_id(properties)
    properties[:workspace_display_id] || Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
  end

  def workspace_name(properties)
    # default value is added until payload is pushed with workspace name
    return properties.dig(:workspace, :name) || get_workspace_name_from_id || I18n.t('audit_log.workspace.global_workspace') unless @entry[:content][:type].eql?('workspace')
    return I18n.t('audit_log.workspace.global_workspace') if action.eql?('create') || properties[:state].eql?(Workspace::WORKSPACE_STATE[:archived])
    properties[:name]
  end

  def get_workspace_name_from_id
    Account.current.workspaces.find_by(display_id: @workspace_id)&.name
  end

  def workspace_logo(properties, id)
    return if id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    logo_attributes = get_workspace_logo_from_memcache(id)
    return logo_attributes.dig(:ws_logo_meta, :workspace_logo), logo_attributes.dig(:ws_logo_meta, :logo_id), logo_attributes.dig(:ws_logo_meta, :logo_icon) if logo_attributes&.dig(:ws_logo_meta).present?
    return properties[:workspace_logo], (properties.dig(:preferences, :logo_id) || properties[:template_type]) if @entry[:content][:type].eql?('workspace')
    return properties.dig(:workspace, :workspace_logo), properties.dig(:workspace, :logo_id)
  end

  def object_current_id
    'user'.eql?(@entry.dig(:content, :type)) ? @entry[:content][:properties][:id] : @entry[:content][:properties][:user_id]
  end

  def object_current_state
    user_id = get_user_id
    @query = Account.current.all_users_including_guest.find_by(id: user_id)
    return "forgotten" if @query.blank?
    deleted = @query.deleted
    delta = @query.delta
    merged = @query.parent_id?
    return "merged_user" if deleted && merged
    return "deactivated" if deleted && delta
    return "forgotten" if deleted && !delta
    return @query.helpdesk_agent ? 'agent' : 'requester'
  end

  def freshworks_support_label
    user_id = @actor[:id].to_i
    (user_id != 0 && @freshworks_agent_ids.include?(user_id)) ? I18n.t('js_translations.fw_support_agent.title') : ''
  end

  def get_user_id
    'user'.eql?(@entry.dig(:content, :type)) ? @entry[:content][:properties][:id] : @entry[:content][:properties][:user_id]
  end

  def append_original_user_info
    'user'.eql?(object_type(@entry[:content])) && @actor[:original_user_id].present? && @actor[:original_user_name].present? && !@actor[:original_user_id].eql?(@actor[:id])
  end

  attr_reader :action
end
