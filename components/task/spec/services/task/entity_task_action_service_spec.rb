# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Task::EntityTaskActionService, type: :service do
  let(:valid_it_task_params) do
    {
      title: 'Test Task',
      description: 'Test Description',
      owner_id: 1,
      due_date: '2023-12-31T23:59:59Z',
      status: 1,
      stack_rank: 1,
      taskable_type: 'Journey',
      taskable_display_id: 1,
      taskable_id: 1
    }
  end

  let(:valid_entity_params) do
    {
      id: 1,
      owner_id: 1,
      status: 1,
      workspace_id: 1,
      display_id: 123
    }
  end

  let(:valid_form_params) do
    {
      id: 'form_123',
      version: 1
    }
  end

  let(:payload) do
    {
      it_task: valid_it_task_params,
      entity: valid_entity_params,
      form: valid_form_params
    }
  end

  describe '#call' do
    let(:task) {  FactoryBot.build(:it_task) }
    context 'with valid params' do
      it 'creates a new task and returns the task' do
        allow_any_instance_of(Journeys::JourneyService).to receive(:journey_request_objects_response).with([1]).and_return([Journey.new(id: 1)])
        service = Task::EntityTaskActionService.new(payload)
        result = service.call
        expect(result).to be_a(Itil::ItTask)
        expect(result.title).to eq('Test Task')
        expect(result.description).to eq('Test Description')
        expect(result.owner_id).to eq(1)
        expect(result.due_date).to eq('2023-12-31T23:59:59Z')
        expect(result.status).to eq(1)
        expect(result.stack_rank).to eq(1)
        expect(result.taskable_type).to eq('Journey')
        expect(result.task_type).to eq(:form)
      end
    end

    context 'with invalid params' do
      it 'returns a task with errors' do
        invalid_payload = payload.deep_dup
        invalid_payload[:it_task][:title] = nil

        service = Task::EntityTaskActionService.new(invalid_payload)
        result = service.call

        expect(result.errors).not_to be_empty
      end
    end
  end

  describe '#update' do
    let(:task) { FactoryBot.create(:it_task) }

    before do
      allow(task).to receive(:taskable_type).and_return('Journey')
      allow(task).to receive(:taskable_id).and_return(1)
    end

    context 'when source is provided in payload' do
      let(:update_payload) do
        {
          it_task: {
            title: 'Updated Task',
            source: :mapped
          }
        }
      end

      it 'sets the source from payload' do
        allow(Task::TaskUpdateService).to receive(:call).and_return(OpenStruct.new(item: task))

        service = Task::EntityTaskActionService.new(update_payload, :update, task)
        service.call

        expect(task.source).to eq(:mapped)
      end
    end

    context 'when source is not provided in payload' do
      let(:update_payload) do
        {
          it_task: {
            title: 'Updated Task'
          }
        }
      end

      it 'defaults source to :none' do
        allow(Task::TaskUpdateService).to receive(:call).and_return(OpenStruct.new(item: task))

        service = Task::EntityTaskActionService.new(update_payload, :update, task)
        service.call

        expect(task.source).to eq(:none)
      end
    end

  end

  describe '#set_task_source' do
    let(:task) { FactoryBot.create(:it_task) }

    context 'when source is provided' do
      it 'sets the source from payload' do
        update_payload = { it_task: { source: :mapped, title: 'Test' } }
        service = Task::EntityTaskActionService.new(update_payload, :update, task)

        service.set_task_source

        expect(task.source).to eq(:mapped)
      end
    end

    context 'else condition - when source is explicitly set to nil' do
      it 'defaults to :none' do
        update_payload = { it_task: { source: nil, title: 'Test' } }
        service = Task::EntityTaskActionService.new(update_payload, :update, task)

        service.set_task_source

        expect(task.source).to eq(:none)
      end
    end

    context 'else condition - when source key is missing' do
      it 'defaults to :none' do
        update_payload = { it_task: { title: 'Test' } }
        service = Task::EntityTaskActionService.new(update_payload, :update, task)

        service.set_task_source

        expect(task.source).to eq(:none)
      end
    end

    context 'else condition - when source is false' do
      it 'defaults to :none' do
        update_payload = { it_task: { source: false, title: 'Test' } }
        service = Task::EntityTaskActionService.new(update_payload, :update, task)

        service.set_task_source

        expect(task.source).to eq(:none)
      end
    end

    context 'else condition - when it_task itself is nil (safe navigation)' do
      it 'defaults to :none' do
        update_payload = { it_task: nil }
        service = Task::EntityTaskActionService.new(update_payload, :update, task)

        service.set_task_source

        expect(task.source).to eq(:none)
      end
    end
  end
end
