# frozen_string_literal: true

module MajorIncident
  class MiDefaultSectionFieldsFixtureService < MajorIncidentFixtureService
    include Import::CustomField

    def call
      seed_picklist_value if account_mi_picklist.nil?
      account_mi_section.nil? ? seed_new_mi_section : update_section_mappings
      if Current.workspace_creation_seeding.present?
        return unless Workspace.current.non_global_it_like_template?
        Rails.logger.info("Enable MI choice for new workspace and seed section fields: #{Workspace.current}")
        enable_mi_choice_for_workspace
        seed_section_fields
      else
        loop_and_seed_section_and_fields_for_each_esm_workspace
      end
    end

    private

    def loop_and_seed_section_and_fields_for_each_esm_workspace
      # TODO: MIM:GA get rid of below block
      prev = Workspace.current
      it_like_workspaces.each do |workspace|
        workspace.make_current
        enable_mi_choice_for_workspace
        seed_section_fields
      end
    ensure
      prev ? prev.make_current : Workspace.reset_current
    end

    def section_field_is_present?
      Workspace.current.ticket_fields.detect { |field| field.name.eql?(get_mi_custom_fields_hash[0][:name]) }.present?
    end

    def seed_new_mi_section
      seed_section
    end

    def seed_picklist_value
      Rails.logger.info("Seeding picklist value for default_ticket_type: #{default_ticket_type}")
      # Adding MI picklist value
      default_ticket_type.picklist_values.find_or_initialize_by(value: TicketConstants::MAJOR_INCIDENT) do |picklist_value|
        picklist_value.position = default_ticket_type.ticket_picklist_value_from_cache.map { |f| f[:position] }.max.to_i + 1
      end

      # Set default_ticket_type field options for sections
      type_field_options = { 'meta' => { 'visible_in_approvals_page' => false }, 'section_present' => true }
      default_ticket_type.field_options ||= {}
      default_ticket_type.field_options.merge!(type_field_options)
      default_ticket_type.save!
    end

    def enable_mi_choice_for_workspace
      # Enable INC & MI choice in all IT like workspaces
      mapping = default_ticket_type.field_choice_ws_mappings.find_by(workspace_id: Workspace.current.display_id)
      inc_picklist_value = default_ticket_type.picklist_values.detect { |f| f[:value] == TicketConstants::INCIDENT }
      mi_picklist_value = default_ticket_type.picklist_values.detect { |f| f[:value] == TicketConstants::MAJOR_INCIDENT }
      return if mapping.nil?
      enable_mi_choice(inc_picklist_value, mi_picklist_value, mapping)
    end

    def enable_mi_choice(inc_picklist_value, mi_picklist_value, mapping)
      choice_options = JSON.parse(mapping.choice_options)
      Rails.logger.info('Enabling MI choice if INC already enabled for the current workspace')
      if choice_options['enabled_choices'].include?(inc_picklist_value.display_id)
        choice_options['enabled_choices'] << mi_picklist_value.display_id unless choice_options['enabled_choices'].include?(mi_picklist_value.display_id)
      end

      Rails.logger.debug("Post Enabled choices: #{choice_options['enabled_choices']}")
      mapping.choice_options = JSON.dump(choice_options)
      mapping.save
    end

    def seed_section
      major_incident_picklist = default_ticket_type.picklist_values.detect { |f| f[:value] == TicketConstants::MAJOR_INCIDENT }
      Rails.logger.info("Seeding section for major_incident_picklist: #{major_incident_picklist}")

      # Seed sections and mappings
      mi_seeded_section = Account.current.sections.ticket_sections.build(label: 'Major incident default fields', field_id: default_ticket_type.id)
      mi_seeded_section.section_picklist_mappings.helpdesk_type.build(picklist_id: major_incident_picklist[:id])
      mi_seeded_section.save!
      mi_seeded_section
    end

    def seed_section_fields
      Rails.logger.info("Seeding section fields for account_mi_section: #{account_mi_section}")
      position = 0
      seeded_ticket_fields = seed_ticket_fields.each(&:save)
      return if seeded_ticket_fields.empty?

      account_mi_section.section_fields << seeded_ticket_fields.map do |cus_ticket_field|
        cus_ticket_field.section_fields.build(position: position += 1, section: account_mi_section)
      end
      account_mi_section.save!
    end

    def seed_ticket_fields
      # Workspace.current will act as Account.current for non-esm
      custom_fields_hash = get_mi_custom_fields_hash
      return [] if custom_fields_hash.empty?

      ticket_fields = Workspace.current.ticket_fields
      seeded_custom_ticket_fields = custom_fields_hash.collect do |field|
        ctf = ticket_fields.build(field.slice(*Import::CustomField::TICKET_FIELD_ACCESSIBLE_KEYS))
        ctf.build_field_mapping({position: field[:position]})
        ctf
      end

      seeded_custom_ticket_fields.each { |hash| hash[:workspace_id] = Workspace.current.display_id }
      ff_meta_object = ff_meta_data(custom_fields_hash[0], Account.current)
      ff_def_entry = FlexifieldDefEntry.new ff_meta_object
      seeded_custom_ticket_fields[0].flexifield_def_entry = ff_def_entry
      seeded_custom_ticket_fields
    end

    def get_mi_custom_fields_hash
      major_incident_types = [{ value: 'Full outage', position: 1 }, { value: 'Partial outage', position: 2 }, { value: 'Performance degradation', position: 3 }]
      custom_dropdown_options = { 'section' => true, 'meta' => { 'visible_in_approvals_page' => false, 'section_present' => false } }
      custom_field_options = { 'section' => true, 'meta' => { 'visible_in_approvals_page' => false } }
      existing_fields = Workspace.current.ticket_fields.map(&:name)
      [
        { name: "major_incident_type_#{Account.current.id}", label: 'Major incident type', label_in_portal: 'Major incident type', type: 'dropdown', field_type: 'custom_dropdown', visible_in_portal: 0, editable_in_portal: 0, position: 1, field_options: custom_dropdown_options, workspace: Workspace.current, picklist_values_attributes: major_incident_types },
        { name: "business_impact_#{Account.current.id}", label: 'Business impact', label_in_portal: 'Business impact', field_type: 'custom_paragraph', visible_in_portal: 0, editable_in_portal: 0, position: 1, field_options: custom_field_options, workspace: Workspace.current },
        { name: "impacted_locations_#{Account.current.id}", label: 'Impacted locations', label_in_portal: 'Impacted locations', field_type: 'custom_text', visible_in_portal: 0, editable_in_portal: 0, position: 2, field_options: custom_field_options, workspace: Workspace.current },
        { name: "no_of_customers_impacted_#{Account.current.id}", label: 'No. of customers impacted', label_in_portal: 'No. of customers impacted', field_type: 'custom_text', visible_in_portal: 0, editable_in_portal: 0, position: 3, field_options: custom_field_options, workspace: Workspace.current }
      ].reject { |field| existing_fields.include?(field[:name]) }
    end

    def update_section_mappings
      major_incident_picklist = default_ticket_type.picklist_values.detect { |f| f[:value] == TicketConstants::MAJOR_INCIDENT }

      # Seed sections and mappings
      mi_seeded_section = Account.current.sections.ticket_sections.find_by(label: ['Major incident fields', 'Major incident default fields'], field_id: default_ticket_type.id)
      mi_seeded_section.section_picklist_mappings.helpdesk_type.update(picklist_id: major_incident_picklist[:id])
    end
  end
end
