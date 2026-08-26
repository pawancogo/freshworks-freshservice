# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Solution::KnowledgeCue::KbaseInsightsOnboarder, type: :helper  do
  let(:freddy_config) { double('freddy_config') }
  let(:account) { instance_double(Account, id: 123) }
  let(:onboarder) { described_class.new(freddy_config: freddy_config) }

  before do
    allow(Account).to receive(:current).and_return(account)
  end

  describe '#initialize' do
    it 'sets the params instance variable' do
      expect(onboarder.instance_variable_get(:@freddy_config)).to eq(freddy_config)
    end
  end

  describe '#call' do
    context 'when kbase_insights_toggle_state_changed? returns false' do
      before do
        allow(onboarder).to receive(:kbase_insights_toggle_state_changed?).and_return(false)
      end

      it 'does not call seed_kbase_insights_ticket_source' do
        expect(onboarder).not_to receive(:seed_kbase_insights_ticket_source)
        onboarder.call
      end

      it 'returns nil' do
        expect(onboarder.call).to be_nil
      end
    end

    context 'when kbase_insights_toggle_state_changed? returns true' do
      before do
        allow(onboarder).to receive(:kbase_insights_toggle_state_changed?).and_return(true)
      end

      it 'calls seed_kbase_insights_ticket_source' do
        expect(onboarder).to receive(:seed_kbase_insights_ticket_source)
        onboarder.call
      end
    end
  end

  describe '#seed_kbase_insights_ticket_source' do
    context 'when kbase_insights_ticket_source is present' do
      let(:existing_source) { double('ticket_source') }

      before do
        allow(onboarder).to receive(:kbase_insights_ticket_source).and_return(existing_source)
      end

      it 'does not call create_ticket_source' do
        expect(onboarder).not_to receive(:create_ticket_source)
        onboarder.seed_kbase_insights_ticket_source
      end

      it 'returns nil' do
        expect(onboarder.seed_kbase_insights_ticket_source).to be_nil
      end
    end

    context 'when kbase_insights_ticket_source is not present' do
      before do
        allow(onboarder).to receive(:kbase_insights_ticket_source).and_return(nil)
      end

      it 'calls create_ticket_source' do
        expect(onboarder).to receive(:create_ticket_source)
        onboarder.seed_kbase_insights_ticket_source
      end
    end
  end

  describe 'private methods' do
    describe '#kbase_insights_toggle_state_changed?' do
      context 'when params.previous_changes["config"] is blank' do
        before do
          allow(freddy_config).to receive(:previous_changes).and_return({ 'config' => nil })
        end

        it 'returns false' do
          expect(onboarder.send(:kbase_insights_toggle_state_changed?)).to be false
        end
      end

      context 'when params.previous_changes["config"] is not blank' do
        let(:old_config) { { 'kbase_insights' => true } }
        let(:new_config) { { 'kbase_insights' => false } }

        before do
          allow(freddy_config).to receive(:previous_changes).and_return({ 'config' => [old_config, new_config] })
        end

        context 'when kbase_insights value changed' do
          it 'returns true' do
            expect(onboarder.send(:kbase_insights_toggle_state_changed?)).to be true
          end
        end

        context 'when kbase_insights value did not change' do
          let(:new_config) { { 'kbase_insights' => true } }

          it 'returns false' do
            expect(onboarder.send(:kbase_insights_toggle_state_changed?)).to be false
          end
        end
      end
    end

    describe '#kbase_insights_ticket_source' do
      let(:ticket_sources) { [source1, source2, source3] }
      let(:source1) { double('source1', knowledge_cue?: false) }
      let(:source2) { double('source2', knowledge_cue?: true) }
      let(:source3) { double('source3', knowledge_cue?: false) }

      before do
        allow(account).to receive(:ticket_sources_from_cache).and_return(ticket_sources)
      end

      it 'returns the ticket source that is a knowledge_cue' do
        result = onboarder.send(:kbase_insights_ticket_source)
        expect(result).to eq(source2)
      end

      context 'when no knowledge_cue source exists' do
        let(:ticket_sources) { [source1, source3] }

        it 'returns nil' do
          result = onboarder.send(:kbase_insights_ticket_source)
          expect(result).to be_nil
        end
      end
    end

    describe '#create_ticket_source' do
      let(:ticket_sources_collection) { double('ticket_sources_collection') }
      let(:default_sources) { [double('source', position: 10)] }
      let(:field) { double('field') }

      before do
        allow(account).to receive(:ticket_sources).and_return(ticket_sources_collection)
        allow(ticket_sources_collection).to receive(:build).and_return(field)
        allow(Helpdesk::TicketSource).to receive(:default_sources).and_return(default_sources)
        allow(field).to receive(:choice_id=)
        allow(field).to receive(:position=)
        allow(field).to receive(:default=)
        allow(field).to receive(:save!)
      end

      it 'builds a new ticket source with correct attributes' do
        expect(ticket_sources_collection).to receive(:build).with(
          visible: true,
          field_type: Itil::FieldChoice::FIELD_TYPE[:ticket_source],
          value: 'knowledge_cues'
        )
        onboarder.send(:create_ticket_source)
      end

      it 'sets the choice_id correctly' do
        expect(field).to receive(:choice_id=).with(TicketConstants::SOURCE_KEYS_BY_TOKEN[:knowledge_cues])
        onboarder.send(:create_ticket_source)
      end

      it 'sets the position to last default source position + 1' do
        expect(field).to receive(:position=).with(11)
        onboarder.send(:create_ticket_source)
      end

      it 'sets default to true' do
        expect(field).to receive(:default=).with(true)
        onboarder.send(:create_ticket_source)
      end

      it 'saves the field' do
        expect(field).to receive(:save!)
        onboarder.send(:create_ticket_source)
      end

      context 'when an error occurs during save' do
        let(:error) { StandardError.new('Save failed') }

        before do
          allow(field).to receive(:save!).and_raise(error)
          allow(Rails.logger).to receive(:error)
          allow(NewRelic::Agent).to receive(:notice_error)
        end

        it 'logs the error' do
          expect(Rails.logger).to receive(:error).with(
            "Error while saving knowledge_cues source for acc_id - #{account.id} - Save failed"
          )
          onboarder.send(:create_ticket_source)
        end

        it 'notifies NewRelic of the error' do
          expect(NewRelic::Agent).to receive(:notice_error).with(
            error,
            { error_desc: "Error while saving knowledge_cues source - #{account.id}" }
          )
          onboarder.send(:create_ticket_source)
        end

        it 'does not re-raise the error' do
          expect { onboarder.send(:create_ticket_source) }.not_to raise_error
        end
      end
    end
  end
end
