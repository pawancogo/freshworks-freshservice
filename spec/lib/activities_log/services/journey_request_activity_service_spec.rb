# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ActivitiesLog::Services::JourneyRequestActivityService, type: :unit do
  let(:transformer) { double('Transformer') }
  let(:activity_changes) do
    {
      id: 123,
      name: 'Test Journey Request'
    }
  end
  let(:service) { described_class.new(activity_changes, key, transformer: transformer) }

  describe '#construct_journey_request_activity' do
    context 'when action is attached' do
      let(:key) { :attached }

      context 'with valid ID' do
        it 'generates link and returns attached activity content' do
          expect(transformer).to receive(:generate_link).with({
            type: :journey_request,
            id: 123,
            name: 'Test Journey Request'
          }).and_return('<a href="/journey_requests/123">Test Journey Request</a>')

          expect(I18n).to receive(:t).with(
            'ticket_activities.journey_request_attached',
            module_link: '<a href="/journey_requests/123">Test Journey Request</a>',
            associated_module: :journey
          ).and_return('associated the Journey Request <a href="/journey_requests/123">Test Journey Request</a>')

          result = service.construct_journey_request_activity

          expect(result).to eq('associated the Journey Request <a href="/journey_requests/123">Test Journey Request</a>')
        end
      end

      context 'with ID -1' do
        let(:activity_changes) do
          {
            id: -1,
            name: 'Test Journey Request'
          }
        end

        it 'does not generate link and returns attached activity content' do
          expect(transformer).not_to receive(:generate_link)

          expect(I18n).to receive(:t).with(
            'ticket_activities.journey_request_attached',
            module_link: '',
            associated_module: :journey
          ).and_return('associated the Journey Request')

          result = service.construct_journey_request_activity

          expect(result).to eq('associated the Journey Request')
        end
      end
    end

    context 'when action is detached' do
      let(:key) { :detached }

      context 'with valid ID' do
        it 'generates link and returns detached activity content' do
          expect(transformer).to receive(:generate_link).with({
            type: :journey_request,
            id: 123,
            name: 'Test Journey Request'
          }).and_return('<a href="/journey_requests/123">Test Journey Request</a>')

          expect(I18n).to receive(:t).with(
            'ticket_activities.module_detached',
            module_link: '<a href="/journey_requests/123">Test Journey Request</a>',
            associated_module: :journey
          ).and_return('detached ticket from journey <a href="/journey_requests/123">Test Journey Request</a>')

          result = service.construct_journey_request_activity

          expect(result).to eq('detached ticket from journey <a href="/journey_requests/123">Test Journey Request</a>')
        end
      end

      context 'with ID -1' do
        let(:activity_changes) do
          {
            id: -1,
            name: 'Test Journey Request'
          }
        end

        it 'does not generate link and returns detached activity content' do
          expect(transformer).not_to receive(:generate_link)

          expect(I18n).to receive(:t).with(
            'ticket_activities.module_detached',
            module_link: '',
            associated_module: :journey
          ).and_return('detached ticket from journey')

          result = service.construct_journey_request_activity

          expect(result).to eq('detached ticket from journey')
        end
      end
    end

    context 'with attached_association key' do
      let(:key) { :attached_association }

      it 'treats it as attached action' do
        expect(transformer).to receive(:generate_link).with({
          type: :journey_request,
          id: 123,
          name: 'Test Journey Request'
        }).and_return('<a href="/journey_requests/123">Test Journey Request</a>')

        expect(I18n).to receive(:t).with(
          'ticket_activities.journey_request_attached',
          module_link: '<a href="/journey_requests/123">Test Journey Request</a>',
          associated_module: :journey
        ).and_return('associated the Journey Request <a href="/journey_requests/123">Test Journey Request</a>')

        result = service.construct_journey_request_activity

        expect(result).to eq('associated the Journey Request <a href="/journey_requests/123">Test Journey Request</a>')
      end
    end

    context 'with detached_association key' do
      let(:key) { :detached_association }

      it 'treats it as detached action' do
        expect(transformer).to receive(:generate_link).with({
          type: :journey_request,
          id: 123,
          name: 'Test Journey Request'
        }).and_return('<a href="/journey_requests/123">Test Journey Request</a>')

        expect(I18n).to receive(:t).with(
          'ticket_activities.module_detached',
          module_link: '<a href="/journey_requests/123">Test Journey Request</a>',
          associated_module: :journey
        ).and_return('detached ticket from journey <a href="/journey_requests/123">Test Journey Request</a>')

        result = service.construct_journey_request_activity

        expect(result).to eq('detached ticket from journey <a href="/journey_requests/123">Test Journey Request</a>')
      end
    end
  end
end
