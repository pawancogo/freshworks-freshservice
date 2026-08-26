# frozen_string_literal: true
require 'spec_helper'
RSpec.describe AccountMode::AccountModeHelper, type: :helper do
  let(:host) { Class.new { include AccountMode::AccountModeHelper }.new }
  describe '#build_esm_to_msp_validation_response' do
    it 'returns the standard precheck shape' do
      result = host.send(:build_esm_to_msp_validation_response, applicable: true, portals_to_review: [{ id: 1, name: 'P' }], solution_categories_to_review: [])
      expect(result).to eq(applicable: true, valid: false, portals_to_review: [{ id: 1, name: 'P' }], solution_categories_to_review: [])
    end
    it 'marks valid when both review lists are empty' do
      expect(host.send(:build_esm_to_msp_validation_response, applicable: true)[:valid]).to be true
    end
    it 'marks invalid when only solution_categories_to_review is non-empty' do
      result = host.send(:build_esm_to_msp_validation_response, applicable: true, solution_categories_to_review: [{ id: 2, name: 'Cat' }])
      expect(result[:valid]).to be false; expect(result[:portals_to_review]).to eq([])
    end
    it 'marks invalid when only portals_to_review is non-empty (short-circuits valid)' do
      result = host.send(:build_esm_to_msp_validation_response, applicable: true, portals_to_review: [{ id: 1, name: 'P' }])
      expect(result[:valid]).to be false; expect(result[:solution_categories_to_review]).to eq([])
    end
    it 'returns valid true with empty lists when not applicable' do
      result = host.send(:build_esm_to_msp_validation_response, applicable: false)
      expect(result).to eq(applicable: false, valid: true, portals_to_review: [], solution_categories_to_review: [])
    end
  end
  describe '#build_msp_to_esm_portal_limit_precheck' do
    it 'returns allowed, count, and max' do
      count = Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX + 3
      result = host.send(:build_msp_to_esm_portal_limit_precheck, allowed: false, count: count)
      expect(result).to eq(allowed: false, count: count, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX)
    end
  end
  describe '#render_account_mode_switch_failed' do
    let(:receiver) do
      Class.new do
        include AccountMode::AccountModeHelper
        attr_reader :render_opts, :redirect_uri, :flash
        def initialize = (@flash = {})
        def render(**opts) = (@render_opts = opts)
        def redirect_to(uri) = (@redirect_uri = uri)
        def account_url = '/account'
      end.new
    end
    it 'when esm true, strips applicable/allowed/count/max from JSON and appends errors' do
      precheck = { applicable: true, valid: false, portals_to_review: [{ id: 1, name: 'P' }], solution_categories_to_review: [{ id: 2, name: 'C' }] }
      allow(I18n).to receive(:t).with('account_settings.msp_enable_error', **precheck).and_return('generic error')
      receiver.send(:render_account_mode_switch_failed, esm: true, precheck: precheck, error_message: 'account_settings.msp_enable_error')
      expect(receiver.render_opts).to eq(json: { valid: false, portals_to_review: precheck[:portals_to_review], solution_categories_to_review: precheck[:solution_categories_to_review], errors: [{ message: 'generic error' }] }, status: :unprocessable_entity)
    end
    it 'when esm true and precheck is only MSP→ITSM portal limit keys, JSON is errors only' do
      precheck = { allowed: false, count: 99, max: Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX }
      allow(I18n).to receive(:t).with('account_settings.msp_to_itsm_too_many_portals', **precheck).and_return('too many portals')
      receiver.send(:render_account_mode_switch_failed, esm: true, precheck: precheck, error_message: 'account_settings.msp_to_itsm_too_many_portals')
      expect(receiver.render_opts[:json]).to eq(errors: [{ message: 'too many portals' }]); expect(receiver.render_opts[:status]).to eq(:unprocessable_entity)
    end
    it 'when esm false, sets flash[:error] and redirects to account_url' do
      precheck = { applicable: true, valid: false, portals_to_review: [{ id: 1, name: 'P' }], solution_categories_to_review: [] }
      allow(I18n).to receive(:t).with('account_settings.msp_enable_error', **precheck).and_return('generic error')
      receiver.send(:render_account_mode_switch_failed, esm: false, precheck: precheck, error_message: 'account_settings.msp_enable_error')
      expect(receiver.flash[:error]).to eq('generic error'); expect(receiver.redirect_uri).to eq('/account')
    end
  end
end
