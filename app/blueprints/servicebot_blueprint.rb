# frozen_string_literal: true
class ServicebotBlueprint < ApplicationBlueprint
  view :slack_groups do
    fields 'id', 'realm_channel_name', 'realm_channel_id', 'type', 'is_archived', 'is_whitelisted'
    field 'channel_name' do |group|
      group['realm_channel_name']
    end
    field 'channel_id' do |group|
      group['realm_channel_id']
    end
  end

  view :gchat_spaces do
    # id may be absent in groups list response; use realm_channel_id as identifier for whitelisting
    field 'id' do |group|
      group['id'].presence || group['realm_channel_id']
    end
    field 'realm_channel_id'
    field 'name' do |group|
      group['realm_channel_name']
    end
  end

  view :channel_user do
    field 'slack', if: ->(_field_name, channels, _options) {  channels['slack'] } do |channels|
      ServicebotBlueprint.render_as_hash(channels['slack'], view: :slack_user)
    end
    field :ms_teams, if: ->(_field_name, channels, _options) { channels['ms_teams'] }  do |channels|
      ServicebotBlueprint.render_as_hash(channels['ms_teams'], view: :common_user)
    end
  end
  view :slack_user do
    fields 'first_name', 'last_name', 'profile_image_url', 'status', 'role', 'deleted', 'realm_user_id', 'version'
    field :oauth_url do
      VirtualAgent::App.new(name: :service_bot_slack).user_oauth_url
    end
    field(:oauth_done) { |channel| channel['status'].to_i.eql?(1) }
  end
  view :common_user do
    fields :first_name, :last_name, :status, :role, :deleted, :realm_user_id, :version
    field(:oauth_done) { |channel| channel[:status].to_i.eql?(1) }
  end

  view :msteams_group_parents do
    field :group_parent_id, name: :id
    field  :name
  end

  view :msteams_groups do
    fields :id, :is_whitelisted
    field :realm_channel_name, name: :name
  end

  view :whitelisted_groups do
    fields :id, :is_whitelisted, :is_bot_present
    field :realm_channel_name, name: :name
    field :group_parent, if: ->(_field_name, item, _options) { item[:group_parent].present? } do |item|
      ServicebotBlueprint.render_as_hash(item[:group_parent], view: :group_parent)
    end
  end

  view :group_parent do
    fields :id, :name
  end
end
