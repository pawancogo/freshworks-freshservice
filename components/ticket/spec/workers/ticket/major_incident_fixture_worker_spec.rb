# frozen_string_literal: true
RSpec.describe Ticket::MajorIncidentFixtureWorker, type: :worker do

  describe '#perform' do
    let(:args) { {} }

    before do
      allow(SeedFu::PopulateSeed).to receive(:populate)
    end

    it 'calls PopulateSeed.populate with the correct paths' do
      expect(SeedFu::PopulateSeed).to receive(:populate).with(Workspace::WORKSPACE_PATHS, Workspace::MAJOR_INCIDENT_FIXTURE_PATH)
      described_class.new.perform(args)
    end

    context 'seed_major_incident_default_closure_rule - default closure rules' do

      it 'seeds the default closure if current seed is absent' do
        Current.workspace_creation_seeding = nil
        expect_any_instance_of(MajorIncident::MiDefaultClosureRuleFixtureService).to receive(:call)
        described_class.new.perform(args)
      end

      it 'does not seed the default closure if current seed is present' do
        Current.workspace_creation_seeding = true
        expect_any_instance_of(MajorIncident::MiDefaultClosureRuleFixtureService).not_to receive(:call)
        described_class.new.perform(args)
      end
    end

    context 'seed_pir_template - default template' do

      it 'seeds the default template if current seed is absent' do
        Current.workspace_creation_seeding = nil
        expect(MajorIncident::PostIncidentReport::Template::FixtureService).to receive(:call)
        described_class.new.perform(args)
      end

      it 'does not seed the default template if current seed is present' do
        Current.workspace_creation_seeding = true
        expect(MajorIncident::PostIncidentReport::Template::FixtureService).not_to receive(:call)
        described_class.new.perform(args)
      end
    end

    context 'seed_pir_approval_notifications - email notification' do

      it 'seeds the PIR approval notification if current seed is absent' do
        Current.workspace_creation_seeding = nil
        expect(MajorIncident::PostIncidentReport::EmailNotification::FixtureService).to receive(:call)
        described_class.new.perform(args)
      end

      it 'does not seed the PIR approval notification if current seed is present' do
        Current.workspace_creation_seeding = true
        expect(MajorIncident::PostIncidentReport::EmailNotification::FixtureService).not_to receive(:call)
        described_class.new.perform(args)
      end
    end
  end
end
