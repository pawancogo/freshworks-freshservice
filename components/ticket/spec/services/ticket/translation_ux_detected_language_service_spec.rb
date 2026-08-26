# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::DetectedLanguageService, type: :service do
  describe '#call' do
    let(:user) { instance_double(User, id: 42) }
    let(:change_store) { {} }
    let(:schema_less) do
      double('schema_less').tap do |sl|
        allow(sl).to receive(:detected_languages).and_return({})
        allow(sl).to receive(:detected_languages_change) { change_store }
        allow(sl).to receive(:detected_languages_change=) { |v| change_store.replace(v) }
        allow(sl).to receive(:text_tc04).and_return({})
        allow(sl).to receive(:save!).and_return(true)
      end
    end
    let(:ticket) do
      instance_double(
        Helpdesk::Ticket,
        schema_less_ticket: schema_less,
        ticket_lang_change: nil,
        ticket_lang: nil,
        display_id: 99
      )
    end

    before do
      allow(User).to receive(:current).and_return(user)
      allow(Ticket::TranslationUx::CentralSync).to receive(:dup_text_tc04).and_return({})
      allow(Ticket::TranslationUx::CentralSync).to receive(:push!).and_return(true)
      allow(Copilot::TranslatorMetricsHandler).to receive(:new).and_return(
        instance_double(Copilot::TranslatorMetricsHandler, call: nil)
      )
    end

    it 'returns failure when from_language is missing or locale is not allowed' do
      aggregate_failures do
        result = described_class.new(ticket: ticket, params: ActionController::Parameters.new({}), cname: 'ticket').call
        expect(result.ok).to be false
        expect(result.error_key).to eq(:invalid_language)
        expect(result.http_status).to eq(400)

        result = described_class.new(
          ticket: ticket,
          params: ActionController::Parameters.new(from_language: '__not_a_locale__'),
          cname: 'ticket'
        ).call
        expect(result.ok).to be false
        expect(result.error_key).to eq(:invalid_language)
      end
    end

    it 'resolves from_language from nested ticket params (symbol and string keys)' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first

      params_sym = ActionController::Parameters.new(ticket: { from_language: sample_locale })
      result = described_class.new(ticket: ticket, params: params_sym, cname: :ticket).call
      expect(result.ok).to be true
      expect(result.data[:current_lang]).to eq(sample_locale)

      params_str = ActionController::Parameters.new('ticket' => { 'from_language' => sample_locale })
      result = described_class.new(ticket: ticket, params: params_str, cname: 'ticket').call
      expect(result.ok).to be true
      expect(result.data[:current_lang]).to eq(sample_locale)
    end

    it 'sets previous_lang from ticket_lang_change when present' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)
      t = instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, ticket_lang_change: 'fr', ticket_lang: 'es', display_id: 1)
      expect(described_class.new(ticket: t, params: params, cname: 'ticket').call.data[:previous_lang]).to eq('fr')
    end

    it 'sets previous_lang from detected_languages string ticket key when ticket_lang_change is blank' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)
      allow(schema_less).to receive(:detected_languages).and_return({ 'ticket' => 'de' })
      t = instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, ticket_lang_change: nil, ticket_lang: 'es', display_id: 2)
      expect(described_class.new(ticket: t, params: params, cname: 'ticket').call.data[:previous_lang]).to eq('de')
    end

    it 'sets previous_lang from detected_languages symbol ticket key' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)
      allow(schema_less).to receive(:detected_languages).and_return({ ticket: 'it' })
      t = instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, ticket_lang_change: nil, ticket_lang: 'es', display_id: 3)
      expect(described_class.new(ticket: t, params: params, cname: 'ticket').call.data[:previous_lang]).to eq('it')
    end

    it 'falls back previous_lang to ticket_lang when other sources are blank' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)
      allow(schema_less).to receive(:detected_languages).and_return({})
      t = instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, ticket_lang_change: nil, ticket_lang: 'es', display_id: 4)
      expect(described_class.new(ticket: t, params: params, cname: 'ticket').call.data[:previous_lang]).to eq('es')
    end

    it 'treats nil detected_languages like an empty map for previous_lang' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)
      allow(schema_less).to receive(:detected_languages).and_return(nil)
      t = instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, ticket_lang_change: nil, ticket_lang: 'pl', display_id: 5)
      expect(described_class.new(ticket: t, params: params, cname: 'ticket').call.data[:previous_lang]).to eq('pl')
    end

    it 'merges into existing detected_languages_change' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)
      change_store.replace(other_branch: { x: 1 })

      result = described_class.new(ticket: ticket, params: params, cname: 'ticket').call
      expect(result.ok).to be true
      merged = change_store.deep_symbolize_keys
      expect(merged[:other_branch]).to eq(x: 1)
      expect(merged[:ticket][:current_lang]).to eq(sample_locale)
    end

    it 'persists detected_languages_change and returns success when locale is valid' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)

      result = described_class.new(ticket: ticket, params: params, cname: 'ticket').call

      expect(result.ok).to be true
      expect(result.data[:current_lang]).to eq(sample_locale)
      expect(result.data[:changed_by]).to eq(42)
      expect(result.data[:changed_at]).to be_present
      expect(Ticket::TranslationUx::CentralSync).to have_received(:dup_text_tc04).with(schema_less).twice
      expect(schema_less).to have_received(:save!)
      expect(Ticket::TranslationUx::CentralSync).to have_received(:push!).with(
        ticket: ticket,
        old_text_tc04: {},
        new_text_tc04: {}
      )
    end

    it 'sends detected_languages_change metrics when previous and current differ' do
      prev_loc, curr_loc = Language::AVAILABLE_LOCALES_WITH_ID.keys.first(2)
      params = ActionController::Parameters.new(from_language: curr_loc)
      t = instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, ticket_lang_change: prev_loc, ticket_lang: nil, display_id: 6)
      handler = instance_double(Copilot::TranslatorMetricsHandler, call: true)
      expect(Copilot::TranslatorMetricsHandler).to receive(:new).with(
        params: hash_including(
          module_name: 'Ticket',
          module_id: 6,
          event_type: 'put',
          metric_type: Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:DETECTED_LANGUAGES_CHANGE],
          detected_language: prev_loc,
          changed_language: curr_loc
        )
      ).and_return(handler)
      expect(described_class.new(ticket: t, params: params, cname: 'ticket').call.ok).to be true
    end

    it 'does not send metrics when previous and current language match' do
      loc = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: loc)
      t = instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, ticket_lang_change: loc, ticket_lang: nil, display_id: 6)
      expect(Copilot::TranslatorMetricsHandler).not_to receive(:new)
      expect(described_class.new(ticket: t, params: params, cname: 'ticket').call.ok).to be true
    end

    it 'logs copilot metrics errors but still returns success when emit raises' do
      prev_loc, curr_loc = Language::AVAILABLE_LOCALES_WITH_ID.keys.first(2)
      params = ActionController::Parameters.new(from_language: curr_loc)
      t = instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, ticket_lang_change: prev_loc, ticket_lang: nil, display_id: 6)
      allow(Rails.logger).to receive(:error)
      allow(Copilot::TranslatorMetricsHandler).to receive(:new).and_raise(StandardError.new('metrics failed'))

      result = described_class.new(ticket: t, params: params, cname: 'ticket').call

      expect(result.ok).to be true
      expect(Rails.logger).to have_received(:error).with(a_string_including('[DetectedLanguageService] copilot metrics:')).once
    end

    it 'returns failure with record when save! raises RecordInvalid' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)
      invalid_record = double('invalid_record')
      allow(invalid_record).to receive(:errors).and_return(ActiveModel::Errors.new(invalid_record))
      allow(invalid_record).to receive(:class).and_return(ActiveRecord::Base)
      allow(Rails.logger).to receive(:error)
      allow(schema_less).to receive(:save!).and_raise(ActiveRecord::RecordInvalid.new(invalid_record))

      result = described_class.new(ticket: ticket, params: params, cname: 'ticket').call
      expect(result.ok).to be false
      expect(result.record).to eq(invalid_record)
      expect(Rails.logger).to have_received(:error).with(a_string_including('[DetectedLanguageService]')).once
    end

    it 'returns failure with exception when save! raises a generic error' do
      sample_locale = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      params = ActionController::Parameters.new(from_language: sample_locale)
      allow(Rails.logger).to receive(:error)
      allow(schema_less).to receive(:save!).and_raise(StandardError.new('boom'))

      result = described_class.new(ticket: ticket, params: params, cname: 'ticket').call
      expect(result.ok).to be false
      expect(result.exception).to be_a(StandardError)
      expect(Rails.logger).to have_received(:error).with(a_string_including('[DetectedLanguageService]')).once
    end
  end
end
