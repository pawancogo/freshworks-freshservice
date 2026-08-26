# frozen_string_literal: true
# rubocop:disable all
class MigrationService::Steps::OrganizeWs::ClearCache < MigrationService::Steps::Base
  def perform
    if BaseRedis.get_key(self.class.name).eql?('true')
      MigrationService::AccountService.log(self.class.name, 'SKIPPED_DUE_TO_REDIS')
      return
    end
    @account.clear_workspaces_from_cache

    key = MemcacheKeys.key(:global_workspace, @account.id)
    MemcacheKeys.delete_from_cache(key)

    @account.clear_account_additional_settings_from_cache

    # account groups
    account_groups_cache_key = MemcacheKeys.key(:account_groups, @account.id)
    MemcacheKeys.delete_from_cache(account_groups_cache_key)

    # workspace groups
    @account.workspaces.each { |workspace| workspace.clear_workspace_groups_from_cache }

    # workspace fields
    %w(Itil::ChangeField Itil::ProblemField Itil::ReleaseField Helpdesk::TicketField Itil::ChangeAnalysisField).each do |entity|
      Cache::Memcache::Workspace.clear_field_caches(account_id: @account.id, entity: entity, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    # contact fields
    @account.contact_form.clear_contact_fields_cache

    # workspaces_from_cache
    @account.clear_workspaces_from_cache

    # ws ticket fields
    global_workspace = @account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    key = MemcacheKeys.multi_key(:ws_ticket_fields, @account.id, global_workspace.display_id)
  	MemcacheKeys.delete_from_cache(key)

    %w(Helpdesk::TicketField).each do |entity|
      Cache::Memcache::Workspace.clear_field_caches(account_id: @account.id, entity: entity, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end

    # ticket_types_from_cache
    @account.clear_ticket_types_from_cache
    @account.workspaces.each do |ws|
      ws.clear_ticket_types_from_cache
    end

    # ticket_fields_from_cache
    @account.clear_ticket_fields_from_cache
    @account.workspaces.each do |ws|
      ws.clear_ticket_fields_from_cache
    end

    # ember cache version
    DataVersion::Account.const_get('ENTITY_KEY').keys.each do |entity|
      DataVersion::Account.set(account_id: @account.id, entity: entity)
    end
  end
end
# rubocop:enable all
