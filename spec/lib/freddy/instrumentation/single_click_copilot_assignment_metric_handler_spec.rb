# frozen_string_literal: true

require 'spec_helper'

module Freddy
  module Instrumentation
    RSpec.describe SingleClickCopilotAssignmentMetricHandler, type: :unit do
      let(:account) { double('Account', id: 123) }
      let(:user) { double('User', id: 456) }
      let(:params) { { event_type: 'banner_shown' } }

      before do
        allow(Account).to receive(:current).and_return(account)
        allow(User).to receive(:current).and_return(user)
        allow(account).to receive(:mee_log_metrics_to_copilot_log?).and_return(false)
      end

      describe '#initialize' do
        it 'sets params with indifferent access' do
          handler = described_class.new(params: { event_type: 'banner_shown' })
          expect(handler.instance_variable_get(:@params)[:event_type]).to eq('banner_shown')
          expect(handler.instance_variable_get(:@params)['event_type']).to eq('banner_shown')
        end

        it 'sets current user' do
          handler = described_class.new(params: params)
          expect(handler.instance_variable_get(:@user)).to eq(user)
        end
      end

      describe '#call' do
        context 'with valid event type' do
          it 'calls log_copilot_metrics' do
            handler = described_class.new(params: { event_type: 'banner_shown' })
            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'banner_shown',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(account_id: 123, user_id: 456)
            )
            handler.call
          end
        end

        context 'with invalid event type' do
          it 'returns early without calling log_copilot_metrics' do
            handler = described_class.new(params: { event_type: 'invalid_event' })
            expect(handler).not_to receive(:log_copilot_metrics)
            handler.call
          end
        end

        context 'with nil event type' do
          it 'returns early without calling log_copilot_metrics' do
            handler = described_class.new(params: { event_type: nil })
            expect(handler).not_to receive(:log_copilot_metrics)
            handler.call
          end
        end
      end

      describe 'publishing metrics' do
        it 'calls log_copilot_metrics with correct parameters' do
          handler = described_class.new(params: { event_type: 'banner_shown' })

          expect(handler).to receive(:log_copilot_metrics).with(
            event_type: 'banner_shown',
            context_type: 'single_click_copilot_license_assignment',
            extra_params: hash_including(account_id: 123, user_id: 456)
          )

          handler.call
        end

        it 'actually calls VirtualAgent::Metrics through log_copilot_metrics' do
          handler = described_class.new(params: { event_type: 'banner_shown' })
          allow(handler).to receive(:log_copilot_metrics).and_call_original
          allow(VirtualAgent::Metrics).to receive(:new).and_return(double(call: true))
          allow(Copilot::Metrics).to receive(:new).and_return(double(call: true))

          handler.call

          expect(VirtualAgent::Metrics).to have_received(:new).with(
            hash_including(
              type: 'single_click_copilot_license_assignment',
              source: :freshservice,
              event_type: 'banner_shown'
            )
          )
        end
      end

      describe 'event payload building' do
        it 'includes base attributes for all events' do
          handler = described_class.new(params: { event_type: 'banner_shown' })
          allow(Time).to receive(:current).and_return(Time.parse('2024-01-01 12:00:00 UTC'))

          expect(handler).to receive(:log_copilot_metrics).with(
            event_type: 'banner_shown',
            context_type: 'single_click_copilot_license_assignment',
            extra_params: hash_including(
              account_id: 123,
              user_id: 456,
              timestamp: '2024-01-01T12:00:00Z'
            )
          )

          handler.call
        end

        context 'when Account.current is nil' do
          it 'handles nil account gracefully' do
            allow(Account).to receive(:current).and_return(nil)
            handler = described_class.new(params: { event_type: 'banner_shown' })

            expect(handler).to receive(:log_copilot_metrics) do |args|
              expect(args[:extra_params][:user_id]).to eq(456)
              expect(args[:extra_params]).not_to have_key(:account_id)
            end

            handler.call
          end
        end

        context 'when User.current is nil' do
          it 'handles nil user gracefully' do
            allow(User).to receive(:current).and_return(nil)
            handler = described_class.new(params: { event_type: 'banner_shown' })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'banner_shown',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(account_id: 123)
            )

            handler.call
          end
        end
      end

      describe 'event-specific attributes' do
        context 'banner_shown event' do
          it 'does not include event-specific attributes' do
            handler = described_class.new(params: { event_type: 'banner_shown' })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'banner_shown',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_excluding(:source, :old_license_count, :agent_selection_modified)
            )

            handler.call
          end
        end

        context 'banner_cancelled event' do
          it 'does not include event-specific attributes' do
            handler = described_class.new(params: { event_type: 'banner_cancelled' })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'banner_cancelled',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_excluding(:source, :old_license_count, :agent_selection_modified)
            )

            handler.call
          end
        end

        context 'slider_opened event' do
          context 'with valid source' do
            it 'includes source in payload' do
              handler = described_class.new(params: { event_type: 'slider_opened', source: 'banner' })

              expect(handler).to receive(:log_copilot_metrics).with(
                event_type: 'slider_opened',
                context_type: 'single_click_copilot_license_assignment',
                extra_params: hash_including(source: 'banner')
              )

              handler.call
            end

            it 'accepts freddy_page as valid source' do
              handler = described_class.new(params: { event_type: 'slider_opened', source: 'freddy_page' })

              expect(handler).to receive(:log_copilot_metrics).with(
                event_type: 'slider_opened',
                context_type: 'single_click_copilot_license_assignment',
                extra_params: hash_including(source: 'freddy_page')
              )

              handler.call
            end

            it 'accepts email as valid source' do
              handler = described_class.new(params: { event_type: 'slider_opened', source: 'email' })

              expect(handler).to receive(:log_copilot_metrics).with(
                event_type: 'slider_opened',
                context_type: 'single_click_copilot_license_assignment',
                extra_params: hash_including(source: 'email')
              )

              handler.call
            end
          end

          context 'with invalid source' do
            it 'does not include source in payload' do
              handler = described_class.new(params: { event_type: 'slider_opened', source: 'invalid_source' })

              expect(handler).to receive(:log_copilot_metrics).with(
                event_type: 'slider_opened',
                context_type: 'single_click_copilot_license_assignment',
                extra_params: hash_excluding(:source)
              )

              handler.call
            end
          end

          context 'with nil source' do
            it 'does not include source in payload' do
              handler = described_class.new(params: { event_type: 'slider_opened', source: nil })

              expect(handler).to receive(:log_copilot_metrics).with(
                event_type: 'slider_opened',
                context_type: 'single_click_copilot_license_assignment',
                extra_params: hash_excluding(:source)
              )

              handler.call
            end
          end
        end

        context 'license_growth event' do
          it 'includes old_license_count and assigned_license_count when provided' do
            handler = described_class.new(params: {
              event_type: 'license_growth',
              old_license_count: 10,
              assigned_license_count: 5
            })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'license_growth',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(
                old_license_count: 10,
                assigned_license_count: 5
              )
            )

            handler.call
          end

          it 'excludes old_license_count when not provided' do
            handler = described_class.new(params: {
              event_type: 'license_growth',
              assigned_license_count: 5
            })

            expect(handler).to receive(:log_copilot_metrics) do |args|
              expect(args[:extra_params][:assigned_license_count]).to eq(5)
              expect(args[:extra_params]).not_to have_key(:old_license_count)
            end

            handler.call
          end

          it 'excludes assigned_license_count when not provided' do
            handler = described_class.new(params: {
              event_type: 'license_growth',
              old_license_count: 10
            })

            expect(handler).to receive(:log_copilot_metrics) do |args|
              expect(args[:extra_params][:old_license_count]).to eq(10)
              expect(args[:extra_params]).not_to have_key(:assigned_license_count)
            end

            handler.call
          end
        end

        context 'assign_license_clicked event' do
          it 'includes all attributes when provided' do
            handler = described_class.new(params: {
              event_type: 'assign_license_clicked',
              agent_selection_modified: true,
              initial_agent_ids: [1, 2, 3],
              selected_agent_ids: [1, 2]
            })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'assign_license_clicked',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(
                agent_selection_modified: true,
                initial_agent_ids: [1, 2, 3],
                selected_agent_ids: [1, 2]
              )
            )

            handler.call
          end

          it 'includes agent_selection_modified when false' do
            handler = described_class.new(params: {
              event_type: 'assign_license_clicked',
              agent_selection_modified: false
            })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'assign_license_clicked',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(agent_selection_modified: false)
            )

            handler.call
          end

          it 'excludes agent_selection_modified when nil' do
            handler = described_class.new(params: {
              event_type: 'assign_license_clicked',
              agent_selection_modified: nil
            })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'assign_license_clicked',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_excluding(:agent_selection_modified)
            )

            handler.call
          end

          it 'handles non-array initial_agent_ids' do
            handler = described_class.new(params: {
              event_type: 'assign_license_clicked',
              initial_agent_ids: 'not_an_array'
            })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'assign_license_clicked',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(initial_agent_ids: [])
            )

            handler.call
          end

          it 'handles non-array selected_agent_ids' do
            handler = described_class.new(params: {
              event_type: 'assign_license_clicked',
              selected_agent_ids: 123
            })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'assign_license_clicked',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(selected_agent_ids: [])
            )

            handler.call
          end
        end

        context 'admin_email_sent event' do
          it 'includes admin_ids and low_metrics when provided' do
            handler = described_class.new(params: {
              event_type: 'admin_email_sent',
              admin_ids: [1, 2, 3],
              low_metrics: true
            })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'admin_email_sent',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(
                admin_ids: [1, 2, 3],
                low_metrics: true
              )
            )

            handler.call
          end

          it 'excludes admin_ids when not provided' do
            handler = described_class.new(params: {
              event_type: 'admin_email_sent',
              low_metrics: false
            })

            expect(handler).to receive(:log_copilot_metrics) do |args|
              expect(args[:extra_params][:low_metrics]).to eq(false)
              expect(args[:extra_params]).not_to have_key(:admin_ids)
            end

            handler.call
          end

          it 'handles non-array admin_ids' do
            handler = described_class.new(params: {
              event_type: 'admin_email_sent',
              admin_ids: 'not_an_array',
              low_metrics: true
            })

            expect(handler).to receive(:log_copilot_metrics).with(
              event_type: 'admin_email_sent',
              context_type: 'single_click_copilot_license_assignment',
              extra_params: hash_including(admin_ids: [])
            )

            handler.call
          end

          it 'excludes nil admin_ids from payload' do
            handler = described_class.new(params: {
              event_type: 'admin_email_sent',
              admin_ids: nil,
              low_metrics: true
            })

            expect(handler).to receive(:log_copilot_metrics) do |args|
              expect(args[:extra_params][:low_metrics]).to eq(true)
              expect(args[:extra_params]).not_to have_key(:admin_ids)
            end

            handler.call
          end
        end
      end

      describe 'event payload memoization' do
        it 'memoizes event_payload' do
          handler = described_class.new(params: { event_type: 'banner_shown' })
          allow(Time).to receive(:current).and_return(Time.parse('2024-01-01 12:00:00 UTC'))

          first_call = handler.send(:event_payload)
          allow(Time).to receive(:current).and_return(Time.parse('2024-01-01 13:00:00 UTC'))
          second_call = handler.send(:event_payload)

          expect(first_call[:timestamp]).to eq(second_call[:timestamp])
        end
      end
    end
  end
end
