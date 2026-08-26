# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::TicketUserPreferencesService, type: :service do
  describe '#initialize' do
    it 'captures User.current.id for the request' do
      user = instance_double(User, id: 7)
      ticket = instance_double(Helpdesk::Ticket, schema_less_ticket: instance_double(Helpdesk::SchemaLessTicket))
      allow(User).to receive(:current).and_return(user)
      service = described_class.new(ticket: ticket, params: ActionController::Parameters.new, cname: :ticket)
      expect(service.instance_variable_get(:@user_id)).to eq(7)
    end
  end

  describe '#call' do
    let(:user) { instance_double(User, id: 7) }
    let(:schema_less) do
      instance_double(
        Helpdesk::SchemaLessTicket,
        reply_translation_disabled_user_ids: [],
        text_tc04: {}
      )
    end
    let(:ticket) do
      instance_double(Helpdesk::Ticket, schema_less_ticket: schema_less, display_id: 55)
    end

    before do
      allow(User).to receive(:current).and_return(user)
      allow(Ticket::TranslationUx::CentralSync).to receive(:dup_text_tc04).and_return({})
      allow(Ticket::TranslationUx::CentralSync).to receive(:push!).and_return(true)
      allow(schema_less).to receive(:with_lock).and_yield
      allow(schema_less).to receive(:update!).and_return(true)
      allow(schema_less).to receive(:reply_translation_disabled_user_ids).and_return([], [7])
      allow(Copilot::TranslatorMetricsHandler).to receive(:new).and_return(
        instance_double(Copilot::TranslatorMetricsHandler, call: nil)
      )
    end

    it 'returns invalid_field when no toggle param is present' do
      params = ActionController::Parameters.new(ticket: {})
      result = described_class.new(ticket: ticket, params: params, cname: :ticket).call

      expect(result.ok).to be false
      expect(result.error_key).to eq(:invalid_field)
      expect(result.http_status).to eq(400)
    end

    it 'returns success with toggled flag when reply_translation_toggle_disabled is true' do
      params = ActionController::Parameters.new(ticket: { reply_translation_toggle_disabled: true })
      result = described_class.new(ticket: ticket, params: params, cname: :ticket).call

      expect(result.ok).to be true
      expect(result.data[:ticket_user_preferences][:reply_translation_toggle_disabled]).to be true
      expect(Ticket::TranslationUx::CentralSync).to have_received(:dup_text_tc04).with(schema_less).twice
      expect(schema_less).to have_received(:update!).with(reply_translation_disabled_user_ids: [7])
      expect(Ticket::TranslationUx::CentralSync).to have_received(:push!).with(
        ticket: ticket,
        old_text_tc04: {},
        new_text_tc04: {}
      )
    end

    it 'sends reply_translate_turned_off metrics when disabled' do
      handler = instance_double(Copilot::TranslatorMetricsHandler, call: true)
      expect(Copilot::TranslatorMetricsHandler).to receive(:new).with(
        params: hash_including(
          module_name: 'Ticket',
          module_id: 55,
          event_type: 'put',
          metric_type: Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:REPLY_TRANSLATE_TURNED_OFF],
          reply_translation_disabled: true
        )
      ).and_return(handler)
      result = described_class.new(
        ticket: ticket,
        params: ActionController::Parameters.new(ticket: { reply_translation_toggle_disabled: true }),
        cname: :ticket
      ).call
      expect(result.ok).to be true
    end

    it 'sends preview_clicks when preview_clicked is true' do
      metric_types = []
      allow(Copilot::TranslatorMetricsHandler).to receive(:new) do |params:|
        metric_types << params[:metric_type]
        instance_double(Copilot::TranslatorMetricsHandler, call: nil)
      end
      params = ActionController::Parameters.new(
        ticket: {
          ticket_user_preferences: {
            reply_translation_toggle_disabled: true,
            preview_clicked: true
          }
        }
      )
      result = described_class.new(ticket: ticket, params: params, cname: :ticket).call

      expect(result.ok).to be true
      expect(metric_types).to contain_exactly(
        Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:REPLY_TRANSLATE_TURNED_OFF],
        Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:PREVIEW_CLICKS]
      )
    end

    it 'sends reply_translate_turned_off_after_nudge when same_language_nudge_shown is true' do
      metric_types = []
      allow(Copilot::TranslatorMetricsHandler).to receive(:new) do |params:|
        metric_types << params[:metric_type]
        instance_double(Copilot::TranslatorMetricsHandler, call: nil)
      end
      params = ActionController::Parameters.new(
        ticket: {
          ticket_user_preferences: {
            reply_translation_toggle_disabled: true,
            same_language_nudge_shown: true
          }
        }
      )
      result = described_class.new(ticket: ticket, params: params, cname: :ticket).call

      expect(result.ok).to be true
      expect(metric_types).to contain_exactly(
        Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:REPLY_TRANSLATE_TURNED_OFF],
        Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:REPLY_TRANSLATE_TURNED_OFF_AFTER_NUDGE]
      )
    end

    it 'sends reply_translate_failed when has_translation_error is true' do
      metric_types = []
      allow(Copilot::TranslatorMetricsHandler).to receive(:new) do |params:|
        metric_types << params[:metric_type]
        instance_double(Copilot::TranslatorMetricsHandler, call: nil)
      end
      params = ActionController::Parameters.new(
        ticket: {
          ticket_user_preferences: {
            reply_translation_toggle_disabled: true,
            preview_clicked: false,
            has_translation_error: true,
            same_language_nudge_shown: false
          }
        }
      )
      result = described_class.new(ticket: ticket, params: params, cname: :ticket).call

      expect(result.ok).to be true
      expect(metric_types).to contain_exactly(
        Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:REPLY_TRANSLATE_TURNED_OFF],
        Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:REPLY_TRANSLATE_FAILED]
      )
    end

    it 'sends reply_translate_turned_on metrics when re-enabled' do
      allow(schema_less).to receive(:reply_translation_disabled_user_ids).and_return([7], [])
      handler = instance_double(Copilot::TranslatorMetricsHandler, call: true)
      expect(Copilot::TranslatorMetricsHandler).to receive(:new).with(
        params: hash_including(
          module_name: 'Ticket',
          module_id: 55,
          event_type: 'put',
          metric_type: Freddy::CopilotConstants::TRANSLATOR_ACTIONS[:REPLY_TRANSLATE_TURNED_ON],
          reply_translation_disabled: false
        )
      ).and_return(handler)
      result = described_class.new(
        ticket: ticket,
        params: ActionController::Parameters.new(ticket: { reply_translation_toggle_disabled: 0 }),
        cname: :ticket
      ).call
      expect(result.ok).to be true
    end

    it 'logs copilot metrics errors but still returns success when emit raises' do
      allow(Rails.logger).to receive(:error)
      allow(Copilot::TranslatorMetricsHandler).to receive(:new).and_raise(StandardError.new('push failed'))
      result = described_class.new(
        ticket: ticket,
        params: ActionController::Parameters.new(ticket: { reply_translation_toggle_disabled: true }),
        cname: :ticket
      ).call

      expect(result.ok).to be true
      expect(Rails.logger).to have_received(:error).with(a_string_including('[TicketUserPreferencesService] copilot metrics:')).once
    end

    it 'reads toggle from root ticket_user_preferences when present (before ticket body)' do
      params = ActionController::Parameters.new(
        ticket_user_preferences: { reply_translation_toggle_disabled: true },
        ticket: { reply_translation_toggle_disabled: false }
      )
      result = described_class.new(ticket: ticket, params: params, cname: :ticket).call

      expect(result.ok).to be true
      expect(Ticket::TranslationUx::CentralSync).to have_received(:dup_text_tc04).with(schema_less).twice
      expect(schema_less).to have_received(:update!).with(reply_translation_disabled_user_ids: [7])
      expect(Ticket::TranslationUx::CentralSync).to have_received(:push!).with(
        ticket: ticket,
        old_text_tc04: {},
        new_text_tc04: {}
      )
    end

    it 'returns success with toggled false when reply_translation_toggle_disabled is 0' do
      allow(schema_less).to receive(:reply_translation_disabled_user_ids).and_return([7], [])
      params = ActionController::Parameters.new(ticket: { reply_translation_toggle_disabled: 0 })
      result = described_class.new(ticket: ticket, params: params, cname: :ticket).call

      expect(result.ok).to be true
      expect(result.data[:ticket_user_preferences][:reply_translation_toggle_disabled]).to be false
      expect(schema_less).to have_received(:update!).with(reply_translation_disabled_user_ids: [])
    end

    it 'returns failure when update! raises RecordInvalid' do
      allow(schema_less).to receive(:reply_translation_disabled_user_ids).and_return([7], [])
      params = ActionController::Parameters.new(ticket: { reply_translation_toggle_disabled: 0 })
      invalid = double('invalid_record')
      allow(invalid).to receive(:errors).and_return(ActiveModel::Errors.new(invalid))
      allow(invalid).to receive(:class).and_return(ActiveRecord::Base)
      allow(Rails.logger).to receive(:error)
      allow(schema_less).to receive(:update!).and_raise(ActiveRecord::RecordInvalid.new(invalid))

      err_result = described_class.new(ticket: ticket, params: params, cname: :ticket).call
      expect(err_result.ok).to be false
      expect(err_result.record).to eq(invalid)
      expect(Rails.logger).to have_received(:error).with(a_string_including('[TicketUserPreferencesService]')).once
    end

    it 'returns failure when update! raises a generic error' do
      allow(schema_less).to receive(:reply_translation_disabled_user_ids).and_return([7], [])
      params = ActionController::Parameters.new(ticket: { reply_translation_toggle_disabled: 0 })
      allow(Rails.logger).to receive(:error)
      allow(schema_less).to receive(:update!).and_raise(StandardError.new('x'))

      err_result = described_class.new(ticket: ticket, params: params, cname: :ticket).call
      expect(err_result.ok).to be false
      expect(err_result.exception).to be_a(StandardError)
      expect(Rails.logger).to have_received(:error).with(a_string_including('[TicketUserPreferencesService]')).once
    end
  end
end
