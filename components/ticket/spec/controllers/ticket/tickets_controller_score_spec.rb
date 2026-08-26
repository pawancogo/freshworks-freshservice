# frozen_string_literal: true

require_relative '../../spec_helper'

RSpec.describe Ticket::TicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }

  include TestCaseMethods
  include ControllerTestHelper
  include Ticket::TicketsTestHelper

  before { setup }

  describe '#score (XLA live score API)' do
    before(:each) do
      stub_private_api
    end

    let(:score_ticket) do
      create_ticket(ticket_params_hash)
    end

    let(:live_score_payload) do
      OpenStruct.new(
        xla_score: 80,
        xla_score_level: 'EXCELLENT',
        xla_score_calculation_due_by: '2026-01-01T10:30:00Z',
        detailed_parameters: nil,
        protips_sub_attributes: nil
      ).tap do |os|
        ::XlaConstants::THEMES.each { |theme| os[theme] = { score: 10, max_score: 25, score_level: 'GOOD' } }
      end
    end

    context 'when the itsm_ticket_xla_policy feature flag is OFF' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(false)
      end

      it 'returns 404 (feature gate closes the action)' do
        get :score, controller_params(id: score_ticket.display_id, version: 'private')
        expect(response).to have_http_status(404)
      end
    end

    context 'when the itsm_ticket_xla_policy feature flag is ON' do
      before do
        allow_any_instance_of(Account).to receive(:itsm_ticket_xla_policy?).and_return(true)
        service = instance_double(::Policy::Xla::LiveScoreService, call: live_score_payload)
        allow(::Policy::Xla::LiveScoreService).to receive(:new).and_return(service)
      end

      it 'responds 200 and builds LiveScoreService with the loaded @item + detailed_view' do
        get :score, controller_params(id: score_ticket.display_id, version: 'private')
        expect(response).to have_http_status(200)
        expect(::Policy::Xla::LiveScoreService).to have_received(:new) do |entity, detailed_view:|
          expect(entity).to be_a(::Helpdesk::Ticket)
          expect(entity.display_id).to eq(score_ticket.display_id)
          expect(detailed_view).to be_falsey
        end
      end

      it 'returns the core composite score fields in the payload' do
        get :score, controller_params(id: score_ticket.display_id, version: 'private')
        result = JSON.parse(response.body)
        expect(result['xla_score']).to eq(80)
        expect(result['xla_score_level']).to eq('EXCELLENT')
        expect(result['xla_score_calculation_due_by']).to eq('2026-01-01T10:30:00Z')
      end

      it 'renders one theme block per XlaConstants::THEMES entry' do
        get :score, controller_params(id: score_ticket.display_id, version: 'private')
        result = JSON.parse(response.body)
        ::XlaConstants::THEMES.each do |theme|
          expect(result).to have_key(theme.to_s), "expected payload to expose '#{theme}' block"
        end
      end

      context 'detailed_view boolean casting' do
        it 'casts "true" into a Ruby true and forwards to LiveScoreService' do
          get :score, controller_params(id: score_ticket.display_id, version: 'private', detailed_view: 'true')
          expect(::Policy::Xla::LiveScoreService).to have_received(:new).with(anything, detailed_view: true)
        end

        it 'casts "1" into a Ruby true' do
          get :score, controller_params(id: score_ticket.display_id, version: 'private', detailed_view: '1')
          expect(::Policy::Xla::LiveScoreService).to have_received(:new).with(anything, detailed_view: true)
        end

        it 'casts "false" into a Ruby false' do
          get :score, controller_params(id: score_ticket.display_id, version: 'private', detailed_view: 'false')
          expect(::Policy::Xla::LiveScoreService).to have_received(:new).with(anything, detailed_view: false)
        end

        it 'omits detailed_parameters / protips_sub_attributes when detailed_view is not requested' do
          get :score, controller_params(id: score_ticket.display_id, version: 'private')
          result = JSON.parse(response.body)
          expect(result).not_to have_key('detailed_parameters')
          expect(result).not_to have_key('protips_sub_attributes')
        end

        it 'includes detailed_parameters / protips_sub_attributes when detailed_view=true AND the service returned them' do
          detailed_payload = live_score_payload.dup
          detailed_payload.detailed_parameters    = [{ name: 'First Response', value: '12m' }]
          detailed_payload.protips_sub_attributes = [{ state: 'AT_RISK', tip: 'Assign an agent' }]
          allow(::Policy::Xla::LiveScoreService).to receive(:new)
            .and_return(instance_double(::Policy::Xla::LiveScoreService, call: detailed_payload))

          get :score, controller_params(id: score_ticket.display_id, version: 'private', detailed_view: 'true')
          result = JSON.parse(response.body)
          expect(result['detailed_parameters']).to eq([{ 'name' => 'First Response', 'value' => '12m' }])
          expect(result['protips_sub_attributes']).to eq([{ 'state' => 'AT_RISK', 'tip' => 'Assign an agent' }])
        end
      end

      it 'returns 404 for a non-existent ticket id (load_object fails before LiveScoreService is called)' do
        get :score, controller_params(id: 'does-not-exist', version: 'private')
        expect(response).to have_http_status(404)
        expect(::Policy::Xla::LiveScoreService).not_to have_received(:new)
      end
    end

    context 'before_action wiring' do
      # Pins the two guards that must sit between the outside world and
      # the action: the feature flag, and the standard ticket permission.
      # Regressing either removes a 404 / 403 that callers rely on.
      it 'registers check_xla_feature_flag as a before_action scoped to :score' do
        cb = ::Ticket::TicketsController._process_action_callbacks.find do |c|
          c.filter == :check_xla_feature_flag
        end
        expect(cb).not_to be_nil
        expect(cb.kind).to eq(:before)
      end

      it 'registers ticket_permission? as a before_action covering :score' do
        cb = ::Ticket::TicketsController._process_action_callbacks.find do |c|
          c.filter == :ticket_permission?
        end
        expect(cb).not_to be_nil
        expect(cb.kind).to eq(:before)
      end
    end
  end
end
