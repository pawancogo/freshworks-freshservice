# frozen_string_literal: true

# Registers the Google Chat Servicebot app in the integrations catalog on each shard.
# Plan eligibility (e.g. Enterprise) is enforced when customers install/use the app, not via this row.
class InsertServiceBotGchatApplication < ActiveRecord::Migration[6.1]
  shard :all

  def self.up
    application = Integrations::Application.find_or_initialize_by(name: 'service_bot_gchat')
    application.assign_attributes(
      display_name: 'integrations.servicebot.gchat.label',
      description: 'integrations.servicebot.gchat.description',
      account_id: Integrations::Constants::SYSTEM_ACCOUNT_ID,
      listing_order: 56,
      options: {
        direct_install: true,
        auth_url: '/integrations/service_bot/gchat/oauth',
        edit_url: '/a/admin/gchat/settings'
      },
      application_type: 'gchat'
    )
    application.save!
  end

  def self.down
    Integrations::Application.find_by(name: 'service_bot_gchat')&.destroy
  end
end
