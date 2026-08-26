# frozen_string_literal: true

require_relative '../../../spec_helper'

RSpec.describe Ticket::TranslationUx::ApiValidations, type: :unit do
  let(:toggle_key) { described_class::TOGGLE_KEY }
  let(:user_prefs_key) { described_class::USER_PREFS_KEY }

  describe 'constants' do
    it 'pins keys, frozen string aliases, boolean caster, and render helper' do
      expect(described_class::TOGGLE_KEY).to eq(:reply_translation_toggle_disabled)
      expect(described_class::USER_PREFS_KEY).to eq(:ticket_user_preferences)
      expect(described_class::TOGGLE_KEY_STR).to eq(described_class::TOGGLE_KEY.to_s)
      expect(described_class::USER_PREFS_KEY_STR).to eq(described_class::USER_PREFS_KEY.to_s)
      expect(described_class::RENDER_INTERNAL_ERROR).to eq('render_500')
      expect(described_class::REPLY_TRANSLATION_BOOLEAN).to be_a(ActiveModel::Type::Boolean)
    end
  end

  describe '.validate_translation_ux_edit' do
    let(:account) { instance_double(Account, ai_copilot_translation_ux_improvements?: true) }
    let(:user) { instance_double(User) }
    let(:ticket) { instance_double(Helpdesk::Ticket) }

    it 'returns nil, require_feature, or access_denied depending on feature and privileges' do
      aggregate_failures do
        allow(user).to receive(:privilege?).with(:edit_ticket_properties, ticket).and_return(true)
        expect(described_class.validate_translation_ux_edit(account: account, user: user, ticket: ticket)).to be_nil

        allow(account).to receive(:ai_copilot_translation_ux_improvements?).and_return(false)
        err = described_class.validate_translation_ux_edit(account: account, user: user, ticket: ticket)
        expect(err).to eq([:require_feature, 403, { feature: :ai_copilot_translation_ux_improvements }])

        allow(account).to receive(:ai_copilot_translation_ux_improvements?).and_return(true)
        allow(user).to receive(:privilege?).with(:edit_ticket_properties, ticket).and_return(false)
        err = described_class.validate_translation_ux_edit(account: account, user: user, ticket: ticket)
        expect(err).to eq([:access_denied, 403, {}])
      end
    end
  end

  describe '.locale_allowed?' do
    it 'returns true when Language::AVAILABLE_LOCALES_WITH_ID has that key for lang.to_s' do
      sample = Language::AVAILABLE_LOCALES_WITH_ID.keys.first
      aggregate_failures do
        expect(described_class.locale_allowed?(nil)).to be false
        expect(described_class.locale_allowed?('')).to be false
        expect(described_class.locale_allowed?('__not_a_real_locale__')).to be false
        expect(described_class.locale_allowed?(sample)).to be true
        expect(described_class.locale_allowed?(sample.to_sym)).to be true
      end
    end
  end

  describe '.permit_user_preferences_params!' do
    it 'permits TOGGLE_KEY on ticket and under USER_PREFS_KEY' do
      params = ActionController::Parameters.new(
        ticket: {
          toggle_key => true,
          user_prefs_key => { toggle_key => false }
        }
      )
      permitted = described_class.permit_user_preferences_params!(params)
      ticket_params = permitted.require(:ticket)
      expect(ticket_params[toggle_key]).to be true
      expect(ticket_params[user_prefs_key][toggle_key]).to be false
    end

    it 'permits optional metric fields nested under ticket_user_preferences' do
      params = ActionController::Parameters.new(
        ticket: {
          user_prefs_key => {
            toggle_key => true,
            preview_clicked: true,
            has_translation_error: false,
            same_language_nudge_shown: true
          }
        }
      )
      permitted = described_class.permit_user_preferences_params!(params)
      inner = permitted.require(:ticket).require(user_prefs_key)
      expect(inner[:preview_clicked]).to be true
      expect(inner[:has_translation_error]).to be false
      expect(inner[:same_language_nudge_shown]).to be true
    end
  end

  describe '.validate_user_preferences_params!' do
    let(:ticket) { instance_double(Helpdesk::Ticket, display_id: 42) }

    it 'delegates to permit_user_preferences_params! and returns permitted params when valid' do
      params = ActionController::Parameters.new(ticket: { toggle_key => true })
      result = described_class.validate_user_preferences_params!(params, ticket: ticket)
      expect(result.require(:ticket)[toggle_key]).to be true
    end

    it 'logs permit_fail backtrace and re-raises when permit raises UnpermittedParameters' do
      params = ActionController::Parameters.new(ticket: { toggle_key => true })
      err = ActionController::UnpermittedParameters.new(%w[forbidden])
      allow(described_class).to receive(:permit_user_preferences_params!).and_raise(err)
      allow(Rails.logger).to receive(:error)

      expect { described_class.validate_user_preferences_params!(params, ticket: ticket) }.to raise_error(ActionController::UnpermittedParameters)
      expect(Rails.logger).to have_received(:error).once.with(a_string_including('[user_preferences] permit_fail backtrace'))
    end
  end

  describe '.extract_reply_translation_preferences' do
    it 'find_toggle_value + REPLY_TRANSLATION_BOOLEAN: shapes, precedence, booleans/nil/blank, plain Hash paths' do
      extract = ->(params, cname) { described_class.extract_reply_translation_preferences(params, cname) }

      aggregate_failures do
        expect(extract.call(ActionController::Parameters.new('ticket' => { toggle_key.to_s => 'true' }), 'ticket')[toggle_key]).to be true

        nested = ActionController::Parameters.new(
          'ticket' => { user_prefs_key.to_s => { toggle_key.to_s => '0' } }
        )
        expect(extract.call(nested, :ticket)[toggle_key]).to be false
        expect(extract.call(nested, 'ticket')[toggle_key]).to be false

        first_wins = ActionController::Parameters.new(
          user_prefs_key => { toggle_key => true },
          ticket: { toggle_key => false }
        )
        expect(extract.call(first_wins, :ticket)[toggle_key]).to be true

        expect(extract.call(ActionController::Parameters.new(ticket: { toggle_key => 0 }), :ticket)[toggle_key]).to be false
        expect(extract.call(ActionController::Parameters.new(ticket: { toggle_key => false }), :ticket)).to eq(toggle_key => false)
        expect(extract.call(ActionController::Parameters.new(ticket: { toggle_key => true }), :ticket)).to eq(toggle_key => true)

        expect(extract.call(ActionController::Parameters.new(ticket: { user_prefs_key => { toggle_key => true } }), :ticket)[toggle_key]).to be true
        expect(extract.call(ActionController::Parameters.new('ticket' => { toggle_key.to_s => '1' }), 'ticket')[toggle_key]).to be true

        str_only_inner = ActionController::Parameters.new(ticket: { user_prefs_key => { toggle_key.to_s => 'true' } })
        expect(extract.call(str_only_inner, :ticket)[toggle_key]).to be true

        str_nested_key = ActionController::Parameters.new(
          'ticket' => { user_prefs_key.to_s => { toggle_key => true } }
        )
        expect(extract.call(str_nested_key, 'ticket')[toggle_key]).to be true

        expect(extract.call(ActionController::Parameters.new(ticket: { toggle_key.to_s => 'false' }), :ticket)[toggle_key]).to be false
        expect(extract.call(ActionController::Parameters.new(ticket: { toggle_key.to_s => 'true' }), :ticket)[toggle_key]).to be true

        expect(extract.call(ActionController::Parameters.new(ticket: { toggle_key => nil }), :ticket)).to eq({})

        expect(extract.call(ActionController::Parameters.new(ticket: {}), :ticket)).to eq({})
        expect(extract.call(ActionController::Parameters.new(ticket: { toggle_key => '' }), :ticket)).to eq({})
        expect(extract.call(ActionController::Parameters.new(ticket: { toggle_key => '   ' }), :ticket)).to eq({})

        expect(extract.call({ user_prefs_key.to_s => { toggle_key => true }, ticket: { toggle_key => false } }, :ticket)[toggle_key]).to be true
        expect(extract.call({ ticket: { user_prefs_key.to_s => { toggle_key => true } } }, :ticket)[toggle_key]).to be true
        expect(extract.call({ 'ticket' => { toggle_key => true } }, :ticket)[toggle_key]).to be true
        expect(extract.call({ toggle_key => true, ticket: {} }, :ticket)[toggle_key]).to be true
      end
    end

    it 'includes optional metric keys from nested ticket_user_preferences' do
      extract = ->(params, cname) { described_class.extract_reply_translation_preferences(params, cname) }
      params = ActionController::Parameters.new(
        ticket: {
          user_prefs_key => {
            toggle_key => true,
            preview_clicked: true,
            has_translation_error: false,
            same_language_nudge_shown: true
          }
        }
      )
      out = extract.call(params, :ticket)
      expect(out[toggle_key]).to be true
      expect(out[:preview_clicked]).to be true
      expect(out[:has_translation_error]).to be false
      expect(out[:same_language_nudge_shown]).to be true
    end

    it 'skips casting a metric key when its value is nil (unless raw.nil?)' do
      extract = ->(params, cname) { described_class.extract_reply_translation_preferences(params, cname) }
      params = {
        ticket: {
          user_prefs_key => {
            toggle_key => true,
            preview_clicked: nil
          }
        }
      }
      out = extract.call(params, :ticket)
      expect(out[toggle_key]).to be true
      expect(out).not_to have_key(:preview_clicked)
    end

    it 'find_toggle_value skips candidates that do not respond to key? before resolving toggle' do
      params = ActionController::Parameters.new(
        ticket_user_preferences: [],
        ticket: { toggle_key => true }
      )
      out = described_class.extract_reply_translation_preferences(params, :ticket)
      expect(out[toggle_key]).to be true
    end

    it 'nested_prefs returns nil when bucket does not respond to key?' do
      expect(described_class.send(:nested_prefs, 'not-a-hash')).to be_nil
      expect(described_class.send(:nested_prefs, nil)).to be_nil
    end

    it 'nested_prefs reads nested ticket_user_preferences from a hash bucket' do
      bucket = { user_prefs_key => { toggle_key => true } }
      expect(described_class.send(:nested_prefs, bucket)).to eq({ toggle_key => true })
    end
  end

  describe '.render_translation_ux_service_result' do
    let(:controller_class) do
      r500 = Ticket::TranslationUx::ApiValidations::RENDER_INTERNAL_ERROR
      Class.new do
        attr_reader :calls

        def initialize
          @calls = []
        end

        def render_data(data, status: :ok)
          @calls << [:render_data, data, status]
        end

        def render_errors(errors)
          @calls << [:render_errors, errors]
        end

        define_method(r500) do |exception|
          @calls << ['render_500', exception]
        end

        def render_request_error(code, status, opts = {})
          @calls << [:render_request_error, code, status, opts]
        end

        private :render_data, :render_errors, :render_request_error
        private r500
      end
    end

    let(:result_class) do
      Struct.new(:ok, :error_key, :http_status, :data, :record, :exception, :error_options, keyword_init: true)
    end

    it 'dispatches to render_data, render_errors, render_500, or render_request_error' do
      errors = instance_double(ActiveModel::Errors)
      record = instance_double(ActiveRecord::Base, errors: errors)
      exception = StandardError.new('boom')

      aggregate_failures do
        c = controller_class.new
        described_class.render_translation_ux_service_result(c, result_class.new(ok: true, data: { payload: 1 }))
        expect(c.calls).to eq([[:render_data, { payload: 1 }, :ok]])

        c = controller_class.new
        described_class.render_translation_ux_service_result(c, result_class.new(ok: false, record: record))
        expect(c.calls).to eq([[:render_errors, errors]])

        c = controller_class.new
        described_class.render_translation_ux_service_result(c, result_class.new(ok: false, exception: exception))
        expect(c.calls).to eq([['render_500', exception]])

        c = controller_class.new
        described_class.render_translation_ux_service_result(
          c,
          result_class.new(ok: false, error_key: :invalid_language, http_status: 400, error_options: {})
        )
        expect(c.calls).to eq([[:render_request_error, :invalid_language, 400, {}]])

        c = controller_class.new
        described_class.render_translation_ux_service_result(
          c,
          result_class.new(
            ok: false,
            error_key: :require_feature,
            http_status: 403,
            error_options: { feature: :ai_copilot_translation_ux_improvements }
          )
        )
        expect(c.calls).to eq(
          [[:render_request_error, :require_feature, 403, { feature: :ai_copilot_translation_ux_improvements }]]
        )

        # render_request_error when result does not respond to :error_options (else branch for error_opts)
        minimal_result = Object.new
        def minimal_result.ok
          false
        end
        def minimal_result.record
          nil
        end
        def minimal_result.exception
          nil
        end
        def minimal_result.error_key
          :gone
        end
        def minimal_result.http_status
          410
        end
        c = controller_class.new
        described_class.render_translation_ux_service_result(c, minimal_result)
        expect(c.calls).to eq([[:render_request_error, :gone, 410, {}]])

        # nil error_options coerces to {} when present
        c = controller_class.new
        described_class.render_translation_ux_service_result(
          c,
          result_class.new(ok: false, error_key: :bad, http_status: 422, error_options: nil)
        )
        expect(c.calls).to eq([[:render_request_error, :bad, 422, {}]])
      end
    end
  end
end
