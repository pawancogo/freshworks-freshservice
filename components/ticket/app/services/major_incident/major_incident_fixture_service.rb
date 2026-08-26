# frozen_string_literal: true

module MajorIncident
  class MajorIncidentFixtureService < ApplicationService
    include ::Ticket::TicketField::Memcache
    BATCH_SIZE = 300

    # the fixtureservice can be called while seeding new workspace in ESM in which we will seed the fixtures for that particular workspace
    # or it can be called from feature seed callback (this is when when fixture service is seeded as part of plan migration of the account )
    # where in we will be seeding the the fixtures for all the existing 'IT' workspaces if its ESM and for the account if its non-esm
    # ! please ensure that these are backward compatible in both of the above scenarios.
    def call
      return unless Account.current.features.major_incident? && fixtures_not_seeded?

      seed_default_filter_views_for_esm
      seed_default_pir_template
      seed_section_fields
      clear_cache_for_mi
      update_account_data_version
    end

    private

    # Scenario 1: Always returns true if it is ESM account. Because we need to loop through each IT-like workspaces to seed
    # Scenario 2: For non-esm account, either mi_section or mi_picklist is not available, then seeding will start
    def fixtures_not_seeded?
      true
    end

    def require_section_field_seeding?
      account_mi_section.nil?
    end

    def account_mi_section
      @_account_mi_section ||= Account.current.sections.find_by(label: ['Major incident fields', 'Major incident default fields'], field_id: default_ticket_type.id)
    end

    def account_mi_picklist
      @_account_mi_picklist ||= default_ticket_type.picklist_values.find_by(value: TicketConstants::MAJOR_INCIDENT)
    end

    def default_ticket_type
      @_default_ticket_type ||= Account.current.ticket_fields_from_cache.detect { |field| field.field_type.eql?('default_ticket_type') }
    end

    def it_like_workspaces
      Account.current.it_like_workspaces
    end

    def seed_section_fields
      MiDefaultSectionFieldsFixtureService.call
    end

    def seed_default_pir_template
      return unless Current.workspace_creation_seeding.present? && Workspace.current.non_global_it_like_template?
      MajorIncident::PostIncidentReport::Template::FixtureService.call
    end

    def seed_default_filter_views_for_esm
      # for new workspace the views would be seeded as part of db/fixtures/workspaces/10160w_wf_filter.rb
      # TODO: MIM:GA revisit this approach
      return if Current.workspace_creation_seeding.present?
      MiDefaultViewFixtureService.call
    end

    def clear_cache_for_mi
      Account.current.clear_workspaces_from_cache
      clear_cache
      Account.current.clear_picklists_cache
      Account.current.clear_ticket_fields_from_cache
      Account.current.clear_ticket_types_from_cache
      it_like_workspaces.each do |workspace|
        workspace.clear_ticket_fields_from_cache
        workspace.clear_all_ticket_custom_fields
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: Helpdesk::TicketField.name, workspace_id: workspace.display_id)
      end
      Account.current.reload
    end

    def update_account_data_version
      DataVersion::Account.set(account_id: Account.current.id, entity: Helpdesk::TicketField.name)
    end
  end
end
