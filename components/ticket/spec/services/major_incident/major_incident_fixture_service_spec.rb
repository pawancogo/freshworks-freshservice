# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe MajorIncident::MajorIncidentFixtureService do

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

    before_all do
      setup
      @account = @account.make_current
    end

    describe '#seed-default-section-fields' do
      before do
        allow_any_instance_of(MajorIncident::MiDefaultSectionFieldsFixtureService).to receive(:call).and_return(true)
        allow_any_instance_of(described_class).to receive(:clear_cache_for_mi).and_return(true)
      end
      context 'when major incident feature is available and fixture is seeded already' do
        before do
          allow(Account.current.features).to receive(:major_incident?).and_return(true)
          allow_any_instance_of(described_class).to receive(:fixtures_not_seeded?).and_return(false)
        end

        it 'does not seed default views' do
          expect_any_instance_of(described_class).not_to receive(:seed_section_fields)

          described_class.call
        end

        it 'does not clear the cache for major incidents' do
          expect(described_class).not_to receive(:clear_cache_for_mi)

          described_class.call
        end
      end

      context 'when major incident feature is available and fixture is not seeded' do
        before do
          allow(Account.current.features).to receive(:major_incident?).and_return(true)
          allow_any_instance_of(described_class).to receive(:fixtures_not_seeded?).and_return(true)
        end

        context 'default section fields' do
          it 'seeds the default section fields if esm is enabled' do

            expect_any_instance_of(described_class).to receive(:seed_section_fields)

            described_class.call
          end

          it 'does not seed the default section fields if esm is not enabled' do
            allow_any_instance_of(described_class).to receive(:fixtures_not_seeded?).and_return(false)
            expect_any_instance_of(described_class).not_to receive(:seed_section_fields)

            described_class.call
          end

          it 'clear cache if esm is enabled' do

            expect_any_instance_of(described_class).to receive(:clear_cache_for_mi)

            described_class.call
          end
        end
      end
    end

    describe '#seed-default-views' do
      before do
        allow_any_instance_of(MajorIncident::MiDefaultSectionFieldsFixtureService).to receive(:call).and_return(true)
        allow_any_instance_of(described_class).to receive(:clear_cache_for_mi).and_return(true)
      end
      context 'when major incident feature is available and fixture is seeded already' do
        before do
          allow(Account.current.features).to receive(:major_incident?).and_return(true)
          allow_any_instance_of(described_class).to receive(:fixtures_not_seeded?).and_return(false)
        end

        it 'does not seed default views' do
          expect_any_instance_of(described_class).not_to receive(:seed_default_filter_views_for_esm)

          described_class.call
        end
      end

      context 'when major incident feature is available and fixture is not seeded' do
        before do
          allow(Account.current.features).to receive(:major_incident?).and_return(true)
          allow_any_instance_of(described_class).to receive(:fixtures_not_seeded?).and_return(true)
        end

        context 'default views' do
          it 'seeds the default views if esm is enabled and current seed is absent' do

            Current.workspace_creation_seeding = nil
            expect_any_instance_of(MajorIncident::MiDefaultViewFixtureService).to receive(:call)
            described_class.call
          end

          it 'does not seed the default views if esm is enabled but current seed is present' do

            Current.workspace_creation_seeding = true
            expect_any_instance_of(MajorIncident::MiDefaultViewFixtureService).not_to receive(:call)
            described_class.call
          end
        end
      end
    end

    describe '#seed-default-pir-template' do
      before do
        allow_any_instance_of(MajorIncident::PostIncidentReport::Template::FixtureService).to receive(:call).and_return(true)
      end
      context 'when major incident feature is available, flag is not present and fixture is seeded already' do
        before do
          allow(Account.current.features).to receive(:major_incident?).and_return(true)
          allow_any_instance_of(described_class).to receive(:fixtures_not_seeded?).and_return(false)
        end

        it 'does not seed default views' do
          expect_any_instance_of(described_class).not_to receive(:seed_default_pir_template)

          described_class.call
        end
      end

      context 'when major incident feature is available, flag is present and fixture is not seeded' do
        before do
          allow(Account.current.features).to receive(:major_incident?).and_return(true)
          allow_any_instance_of(described_class).to receive(:fixtures_not_seeded?).and_return(true)
        end

        context 'default pir templates' do
          it 'seed the default pir templates if current seed is present and global workspace is false' do

            allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(false)
            Current.workspace_creation_seeding = true
            expect_any_instance_of(MajorIncident::PostIncidentReport::Template::FixtureService).to receive(:call)
            described_class.call
          end

          it 'does not seed the default pir template if current seed is absent and global workspace is true' do

            allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
            Current.workspace_creation_seeding = nil
            expect_any_instance_of(MajorIncident::PostIncidentReport::Template::FixtureService).not_to receive(:call)
            described_class.call
          end

          it 'does not seed the default pir templates if current seed is present and global workspace is true' do

            allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
            Current.workspace_creation_seeding = true
            expect_any_instance_of(MajorIncident::PostIncidentReport::Template::FixtureService).not_to receive(:call)
            described_class.call
          end
        end
      end
    end
  end
end
