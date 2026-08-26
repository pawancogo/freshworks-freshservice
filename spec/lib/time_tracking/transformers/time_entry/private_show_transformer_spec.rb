# frozen_string_literal: true

require 'spec_helper'

module TimeTracking
  module Transformers
    module TimeEntry
      RSpec.describe PrivateShowTransformer, type: :unit do
        include TicketHelper
        include Itil::ItilModuleHelper

        before_all do
          ActsAsTenant.current_tenant = @account
        end

        before(:each) do
          @account.make_current
        end

        let(:workspace) { @account.workspaces.first }
        let(:ticket) { create_ticket({ status: 2, workspace_id: workspace.display_id }) }
        let(:task_for_ticket) do
          task_params = { title: 'Task 1', taskable_type: ticket.class.name, taskable_id: ticket.id }
          create_task(task_params)
        end

        let(:time_entry_response) do
          {
            time_entry: {
              id: '170',
              user_id: @agent.id,
              timer_running: true,
              time_spent: 3600,
              start_time: '2025-10-03T05:39:03.000Z',
              executed_at: '2025-10-03T05:39:03.000Z',
              task_id: task_for_ticket.display_id,
              workspace_id: workspace.display_id,
              parent_workable_id: ticket.display_id,
              parent_workable_type: ticket.class.name,
              billable: true,
              note: 'Working on ticket'
            }
          }
        end

        describe '#call' do
          context 'when mobile_view is false' do
            it 'returns standard response without workspace and parent_workable details' do
              result = described_class.new(
                time_entry_response,
                { view: :private_show, root: :time_entry, mobile_view: false }
              ).call

              expect(result[:time_entry]).to be_present
              expect(result[:time_entry]).not_to have_key(:workspace)
              expect(result[:time_entry]).not_to have_key(:parent_workable)
              # Should have task_id but may not have full task object if task doesn't exist
              expect(result[:time_entry]).to have_key(:task_id)
            end

            it 'skips mobile view processing methods' do
              transformer = described_class.new(
                time_entry_response,
                { view: :private_show, root: :time_entry, mobile_view: false }
              )

              # Verify mobile_view? returns false
              expect(transformer.send(:mobile_view?)).to be_falsy

              result = transformer.call

              # Should not have mobile view fields
              expect(result[:time_entry]).not_to have_key(:workspace)
              expect(result[:time_entry]).not_to have_key(:parent_workable)
            end
          end

          context 'when mobile_view is true' do
            it 'returns mobile view response with workspace and parent_workable details' do
              result = described_class.new(
                time_entry_response,
                { view: :private_show, root: :time_entry, mobile_view: true }
              ).call

              entry = result[:time_entry]
              expect(entry).to be_present

              # Should only have mobile view fields
              expect(entry.keys).to match_array([:id, :executed_at, :workspace, :parent_workable])

              # Verify workspace details
              expect(entry[:workspace]).to be_present
              expect(entry[:workspace][:id]).to eq(workspace.display_id)
              expect(entry[:workspace][:name]).to eq(workspace.name)
              expect(entry[:workspace]).to have_key(:logo_url)

              # Verify parent_workable details
              expect(entry[:parent_workable]).to be_present
              expect(entry[:parent_workable][:display_id]).to eq(ticket.display_id.to_s)
              expect(entry[:parent_workable][:human_display_id]).to eq(ticket.human_display_id)
              expect(entry[:parent_workable][:model]).to eq('ticket')
            end
          end

          context 'when mobile_view option is not provided' do
            it 'defaults to standard response without mobile view' do
              result = described_class.new(
                time_entry_response,
                { view: :private_show, root: :time_entry }
              ).call

              expect(result[:time_entry]).to be_present
              expect(result[:time_entry]).not_to have_key(:workspace)
              expect(result[:time_entry]).not_to have_key(:parent_workable)
            end
          end
        end

        describe 'edge cases for mobile view' do
          context 'when workspace_id is blank' do
            it 'does not add workspace details' do
              response_without_workspace = {
                time_entry: time_entry_response[:time_entry].merge(workspace_id: nil)
              }

              result = described_class.new(
                response_without_workspace,
                { view: :private_show, root: :time_entry, mobile_view: true }
              ).call

              entry = result[:time_entry]
              expect(entry[:workspace]).to be_nil
            end
          end

          context 'when parent_workable_id is blank' do
            it 'does not add parent_workable details' do
              response_without_parent = {
                time_entry: time_entry_response[:time_entry].merge(parent_workable_id: nil)
              }

              result = described_class.new(
                response_without_parent,
                { view: :private_show, root: :time_entry, mobile_view: true }
              ).call

              entry = result[:time_entry]
              expect(entry[:parent_workable]).to be_nil
            end
          end

          context 'when parent_workable_type cannot be constantized' do
            it 'does not add parent_workable details' do
              response_with_invalid_type = {
                time_entry: time_entry_response[:time_entry].merge(
                  parent_workable_type: 'InvalidClass::DoesNotExist'
                )
              }

              result = described_class.new(
                response_with_invalid_type,
                { view: :private_show, root: :time_entry, mobile_view: true }
              ).call

              entry = result[:time_entry]
              expect(entry[:parent_workable]).to be_nil
            end
          end

          context 'when parent workable is not found in database' do
            it 'does not add parent_workable details' do
              response_with_missing_parent = {
                time_entry: time_entry_response[:time_entry].merge(
                  parent_workable_id: 999999,
                  parent_workable_type: 'Helpdesk::Ticket'
                )
              }

              result = described_class.new(
                response_with_missing_parent,
                { view: :private_show, root: :time_entry, mobile_view: true }
              ).call

              entry = result[:time_entry]
              expect(entry[:parent_workable]).to be_nil
            end
          end

          context 'when task_id is blank' do
            it 'sets task_id to nil and it_task_id to nil' do
              response_without_task = {
                time_entry: time_entry_response[:time_entry].merge(task_id: nil)
              }

              result = described_class.new(
                response_without_task,
                { view: :private_show, root: :time_entry, mobile_view: false }
              ).call

              expect(result[:time_entry][:task_id]).to be_nil
              expect(result[:time_entry][:it_task_id]).to be_nil
            end
          end

          context 'when task exists in database' do
            it 'adds task details to response' do
              # Create workspace, ticket, and task
              workspace = @account.workspaces.first
              ticket = create_ticket({ status: 2, workspace_id: workspace.display_id })
              task = create_task({
                title: 'Test Task',
                taskable_type: ticket.class.name,
                taskable_id: ticket.id
              })

              # Build response with the created task's display_id
              response_with_task = {
                time_entry: {
                  id: '170',
                  user_id: @account.users.first.id,
                  timer_running: true,
                  time_spent: 3600,
                  start_time: '2025-10-03T05:39:03.000Z',
                  executed_at: '2025-10-03T05:39:03.000Z',
                  workable_id: task.display_id,  # Use workable_id, not task_id
                  workspace_id: workspace.display_id,
                  parent_workable_id: ticket.display_id,
                  parent_workable_type: ticket.class.name,
                  billable: true,
                  note: 'Working on ticket'
                }
              }

              result = described_class.new(
                response_with_task,
                { view: :private_show, root: :time_entry, mobile_view: false }
              ).call

              # Verify task details are present in the response
              expect(result[:time_entry][:task]).to be_present
              expect(result[:time_entry][:task][:id]).to eq(task.display_id)
              expect(result[:time_entry][:task][:human_display_id]).to eq(task.human_display_id)
              expect(result[:time_entry][:task][:title]).to eq(task.title)
              expect(result[:time_entry][:task][:owner_id]).to eq(task.owner_id)
              expect(result[:time_entry][:it_task_id]).to eq(task.id)
            end
          end

          context 'when task does not exist in database' do
            it 'sets task_id to nil when task is not found' do
              response_with_invalid_task = {
                time_entry: time_entry_response[:time_entry].merge(task_id: 999999)
              }

              result = described_class.new(
                response_with_invalid_task,
                { view: :private_show, root: :time_entry, mobile_view: false }
              ).call

              expect(result[:time_entry][:task_id]).to be_nil
              expect(result[:time_entry][:it_task_id]).to be_nil
            end
          end

          context 'when workspace does not exist in cache' do
            it 'does not add workspace details' do
              response_with_invalid_workspace = {
                time_entry: time_entry_response[:time_entry].merge(workspace_id: 999999)
              }

              result = described_class.new(
                response_with_invalid_workspace,
                { view: :private_show, root: :time_entry, mobile_view: true }
              ).call

              entry = result[:time_entry]
              expect(entry[:workspace]).to be_nil
            end
          end
        end

        describe '#format_seconds_to_hhmm' do
          let(:transformer) do
            described_class.new(time_entry_response, { view: :private_show, root: :time_entry })
          end

          it 'formats seconds to HH:MM format' do
            expect(transformer.send(:format_seconds_to_hhmm, 3661)).to eq('01:01')
          end

          it 'handles nil seconds by converting to 00:00' do
            expect(transformer.send(:format_seconds_to_hhmm, nil)).to eq('00:00')
          end

          it 'handles blank seconds by converting to 00:00' do
            expect(transformer.send(:format_seconds_to_hhmm, '')).to eq('00:00')
          end

          it 'handles zero seconds' do
            expect(transformer.send(:format_seconds_to_hhmm, 0)).to eq('00:00')
          end
        end

        describe '#extract_model_name' do
          let(:transformer) do
            described_class.new(time_entry_response, { view: :private_show, root: :time_entry })
          end

          it 'extracts model name for ticket' do
            expect(transformer.send(:extract_model_name, 'Helpdesk::Ticket')).to eq('ticket')
          end

          it 'extracts model name for change' do
            expect(transformer.send(:extract_model_name, 'Itil::Change')).to eq('change')
          end

          it 'extracts model name for problem' do
            expect(transformer.send(:extract_model_name, 'Itil::Problem')).to eq('problem')
          end

          it 'extracts model name for release' do
            expect(transformer.send(:extract_model_name, 'Itil::Release')).to eq('release')
          end

          it 'handles unknown types by demodulizing and underscoring' do
            expect(transformer.send(:extract_model_name, 'SomeModule::CustomType')).to eq('custom_type')
          end
        end

        describe 'MSP mode fields' do
          before do
            allow(WorkspaceStrategies::Helpers::TimeTracking).to receive(:fetch).with('mode', :itsm).and_return(false)
          end

          context 'when approval field is present in time_entry' do
            it 'includes approval in the response' do
              response_with_approval = {
                time_entry: time_entry_response[:time_entry].merge(
                  end_time: '2025-10-03T06:39:03.000Z',
                  work_type: 'Development',
                  status: 'approved',
                  ts_approval_id: 123,
                  approval: { id: 456, status: 'approved' }
                )
              }

              result = described_class.new(
                response_with_approval,
                { view: :private_show, root: :time_entry, mobile_view: false }
              ).call

              expect(result[:time_entry][:approval]).to eq({ id: 456, status: 'approved' })
              expect(result[:time_entry][:end_time]).to eq('2025-10-03T06:39:03.000Z')
              expect(result[:time_entry][:work_type]).to eq('Development')
              expect(result[:time_entry][:status]).to eq('approved')
              expect(result[:time_entry][:ts_approval_id]).to eq(123)
            end
          end

          context 'when approval field is not present in time_entry' do
            it 'does not include approval in the response' do
              response_without_approval = {
                time_entry: time_entry_response[:time_entry].merge(
                  end_time: '2025-10-03T06:39:03.000Z',
                  work_type: 'Development',
                  status: 'pending',
                  ts_approval_id: 123
                )
              }

              result = described_class.new(
                response_without_approval,
                { view: :private_show, root: :time_entry, mobile_view: false }
              ).call

              expect(result[:time_entry]).not_to have_key(:approval)
              expect(result[:time_entry][:end_time]).to eq('2025-10-03T06:39:03.000Z')
              expect(result[:time_entry][:work_type]).to eq('Development')
            end
          end

          context 'when ts_approval field is present in time_entry' do
            it 'includes ts_approval in the response' do
              response_with_ts_approval = {
                time_entry: time_entry_response[:time_entry].merge(
                  end_time: '2025-10-03T06:39:03.000Z',
                  work_type: 'Development',
                  status: 'approved',
                  ts_approval_id: 123,
                  ts_approval: { id: 789, submitted_at: '2025-10-03T05:00:00.000Z' }
                )
              }

              result = described_class.new(
                response_with_ts_approval,
                { view: :private_show, root: :time_entry, mobile_view: false }
              ).call

              expect(result[:time_entry][:ts_approval]).to eq({ id: 789, submitted_at: '2025-10-03T05:00:00.000Z' })
            end
          end

          context 'when ts_approval field is not present in time_entry' do
            it 'does not include ts_approval in the response' do
              response_without_ts_approval = {
                time_entry: time_entry_response[:time_entry].merge(
                  end_time: '2025-10-03T06:39:03.000Z',
                  work_type: 'Development',
                  status: 'pending',
                  ts_approval_id: 123
                )
              }

              result = described_class.new(
                response_without_ts_approval,
                { view: :private_show, root: :time_entry, mobile_view: false }
              ).call

              expect(result[:time_entry]).not_to have_key(:ts_approval)
            end
          end
        end
      end
    end
  end
end
