# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe MajorIncident::MiDefaultSectionFieldsFixtureService do
  include TicketHelper
  include WorkspaceHelper
  include WorkspacesHelper
  include ControllerHelper
  include Import::CustomField

  describe '#call' do
    def setup
      @account.ticket_fields.where('name LIKE ?', '%major_incident_type%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%business_impact%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%impacted_locations%').destroy_all
      @account.ticket_fields.where('name LIKE ?', '%no_of_customers_impacted%').destroy_all
      # Todo:MI 'Major incident fields' should be cleaned up post migrating all the accounts
      @account.sections.where(label: ['Major incident fields', 'Major incident default fields']).destroy_all

      ticket_type_field = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
      mi_picklist_value = ticket_type_field.picklist_values.find_by(value: TicketConstants::MAJOR_INCIDENT)
      mi_picklist_value.destroy if mi_picklist_value
      ticket_type_field.save
    end

    # Clearing MI fields seeded already from other specs
    before_all do
      setup

    end

    context 'when major incident feature is available and fixture is not seeded ' do
      before do
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
        allow_any_instance_of(Workspace).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields)
        @current_version = DataVersion::Account.version_for(account_id: @account.id, entity: Helpdesk::TicketField.name)
        allow(Account.current.features).to receive(:major_incident?).and_return(true)
        subject.call
      end

      it 'should add major incident option in picklist_values on major_incident fixture seed' do
        picklist_values = @account.ticket_fields.find_by(field_type: 'default_ticket_type').picklist_values
        mi_picklist_value = picklist_values.find_by(value: TicketConstants::MAJOR_INCIDENT).value
        expect(mi_picklist_value).to eq(TicketConstants::MAJOR_INCIDENT)
        expect(picklist_values.detect { |tt| tt.value.eql?(TicketConstants::MAJOR_INCIDENT) }.present?).to eq(true)
      end

      it 'should add section for default_ticket_type on fixture seed' do
        # Todo:MI 'Major incident fields' should be cleaned up post migrating all the accounts
        mi_section = @account.sections.find_by(label: ['Major incident fields', 'Major incident default fields'])
        default_ticket_type = @account.ticket_fields.find_by(field_type: 'default_ticket_type')
        expect(mi_section.field_id).to be_eql(default_ticket_type.id)
      end

      it 'should add custom ticket fields on fixture seed' do
        ticket_fields = @account.reload.ticket_fields
        mi_type_field = ticket_fields.detect { |f| f.name == "major_incident_type_#{@account.id}" }
        expect(mi_type_field).to_not be_nil
        expect(mi_type_field.field_options['section']).to be_eql(true)
        expect(mi_type_field.field_type).to be_eql('custom_dropdown')
        expect(ticket_fields.detect { |f| f.name == "business_impact_#{@account.id}" }.field_type).to be_eql('custom_paragraph')
        expect(ticket_fields.detect { |f| f.name == "impacted_locations_#{@account.id}" }).to_not be_nil
        expect(ticket_fields.detect { |f| f.name == "no_of_customers_impacted_#{@account.id}" }).to_not be_nil
      end

      it 'should change the ticket field data version in redis' do
        new_version = DataVersion::Account.version_for(account_id: @account.id, entity: Helpdesk::TicketField.name)
        expect(new_version).to_not be_eql(@current_version)
      end
    end

    context 'when the target field already exists and MI fields have not been seeded' do
      before do
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
        field_prop = { type: 'text', field_type: 'custom_text', label: 'Business impact', position: 100 }
        create_field(field_prop, @account)
        allow_any_instance_of(Account).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields)
        allow(Account.current.features).to receive(:major_incident?).and_return(true)
        subject.call
      end

      let(:default_ticket_type) { @account.ticket_fields.find_by(field_type: 'default_ticket_type') }
      let(:mi_section) { @account.sections.find_by(label: ['Major incident fields', 'Major incident default fields'], field_id: default_ticket_type.id) }

      after do
        @account.ticket_fields.detect { |f| f.name == "business_impact_#{@account.id}" }.destroy
        setup
        @account.ticket_fields.reload
        allow_any_instance_of(Account).to receive(:ticket_fields_from_cache).and_return(@account.ticket_fields)
      end

      it 'excludes the target field if it already exists' do
        section_fields = mi_section.section_fields.map(&:base_field).map(&:name)
        expect(section_fields).not_to include("business_impact_#{@account.id}")
      end

      it 'seed new major incident fields' do
        section_fields = mi_section.section_fields.map(&:base_field).map(&:name)
        expect(mi_section.section_fields.count).to be_eql(3)
        expect(section_fields).to include("major_incident_type_#{@account.id}")
        expect(section_fields).to include("impacted_locations_#{@account.id}")
        expect(section_fields).to include("no_of_customers_impacted_#{@account.id}")
      end

      it 'seed new major incident section with the expected label' do
        expect(mi_section.label).to be_eql('Major incident default fields')
      end
    end

    context 'should seed mim fields in respective workspaces' do
      before do
        allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(false)
        allow(Account.current.features).to receive(:major_incident?).and_return(true)
      end

      it 'seed new major incident fields properly for single workspaces' do
        it_workspace = create_workspace(
            name: Faker::Name.name, template_type: :it
          )
        setup
        subject.call
        it_workspace_ticket_fields = it_workspace.ticket_fields.where(label:['Major incident type', 'Business impact', 'Impacted locations', 'No. of customers impacted'], workspace_id: it_workspace.display_id)
        expect(it_workspace_ticket_fields.map(&:workspace_id)).to be_eql(4.times.map { it_workspace.display_id })
      end

      it 'seed new major incident fields properly for multiple workspaces' do
        it_workspace2 = create_workspace(
          name: Faker::Name.name, template_type: :it
        )
        setup
        subject.call
        finance_workspace = create_workspace(
          name: Faker::Name.name, template_type: :finance
        )
        it_workspace3 = create_workspace(
          name: Faker::Name.name, template_type: :it
        )
        it_workspace2_ticket_fields = it_workspace2.ticket_fields.where(label:['Major incident type', 'Business impact', 'Impacted locations', 'No. of customers impacted'], workspace_id: it_workspace2.display_id)
        expect(it_workspace2_ticket_fields.map(&:workspace_id)).to be_eql(4.times.map { it_workspace2.display_id })

        finance_workspace_ticket_fields = finance_workspace.ticket_fields.where(label:['Major incident type', 'Business impact', 'Impacted locations', 'No. of customers impacted'], workspace_id: finance_workspace.display_id)
        expect(finance_workspace_ticket_fields.count).to be_eql(0)

        it_workspace3_ticket_fields = it_workspace3.ticket_fields.where(label:['Major incident type', 'Business impact', 'Impacted locations', 'No. of customers impacted'], workspace_id: it_workspace3.display_id)
        expect(it_workspace3_ticket_fields.map(&:workspace_id)).to be_eql(4.times.map { it_workspace3.display_id })
      end

      it 'major incident fields should not seed mi fields for global workspaces' do
        allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
        global_workspace = create_workspace(
          name: Faker::Name.name
        )
        setup
        subject.call
        global_workspace_ticket_fields = global_workspace.ticket_fields.where(label:['Major incident type', 'Business impact', 'Impacted locations', 'No. of customers impacted'], workspace_id: global_workspace.display_id)
        expect(global_workspace_ticket_fields.count).to be_eql(0)
      end
    end
  end
end
