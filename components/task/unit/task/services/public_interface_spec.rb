# frozen_string_literal: true

require "#{ROOT}/components/task/lib/task/services/public_interface"

RSpec.describe Task::Services::PublicInterface, type: :unit do
  subject(:public_interface) { described_class.new }

  before do
    stub_const('Account', Class.new) unless defined?(Account)
    allow(Account).to receive(:current)
  end

  describe '#initialize' do
    it 'creates instance without parameters' do
      expect { described_class.new }.not_to raise_error
    end

    it 'does not accept initialization parameters' do
      expect { described_class.new('unexpected_param') }.to raise_error(ArgumentError, /wrong number of arguments/)
    end
  end

  describe '#load_entity' do
    let(:account) { instance_double('Account') }
    let(:itil_tasks_relation) { instance_double('ActiveRecord::Relation') }
    let(:entity) { instance_double('Itil::Task', display_id: 123) }

    before do
      allow(account).to receive(:itil_tasks).and_return(itil_tasks_relation)
    end

    it 'loads entity for problem_task type' do
      allow(itil_tasks_relation).to receive(:find_by).and_return(entity)

      result = public_interface.load_entity(entity_id: 123, entity_type: :problem_task, account: account)

      expect(itil_tasks_relation).to have_received(:find_by).with(
        display_id: 123,
        taskable_type: 'Itil::Problem'
      )
      expect(result).to eq(entity)
    end

    it 'loads entity for change_task type' do
      allow(itil_tasks_relation).to receive(:find_by).and_return(entity)

      result = public_interface.load_entity(entity_id: 456, entity_type: :change_task, account: account)

      expect(itil_tasks_relation).to have_received(:find_by).with(
        display_id: 456,
        taskable_type: 'Itil::Change'
      )
      expect(result).to eq(entity)
    end

    it 'loads entity for ticket_task type' do
      allow(itil_tasks_relation).to receive(:find_by).and_return(entity)

      result = public_interface.load_entity(entity_id: 789, entity_type: :ticket_task, account: account)

      expect(itil_tasks_relation).to have_received(:find_by).with(
        display_id: 789,
        taskable_type: 'Helpdesk::Ticket'
      )
      expect(result).to eq(entity)
    end

    it 'uses Account.current when account is not provided' do
      current_account = instance_double('Account')
      current_itil_tasks_relation = instance_double('ActiveRecord::Relation')

      allow(Account).to receive(:current).and_return(current_account)
      allow(current_account).to receive(:itil_tasks).and_return(current_itil_tasks_relation)
      allow(current_itil_tasks_relation).to receive(:find_by).and_return(entity)

      result = public_interface.load_entity(entity_id: 123, entity_type: :problem_task)

      expect(Account).to have_received(:current)
      expect(result).to eq(entity)
    end

    it 'returns nil when entity is not found' do
      allow(itil_tasks_relation).to receive(:find_by).and_return(nil)

      result = public_interface.load_entity(entity_id: 999, entity_type: :problem_task, account: account)

      expect(result).to be_nil
    end
  end

  describe 'private method #taskable_type' do
    it 'maps problem_task to Itil::Problem' do
      result = public_interface.send(:taskable_type, :problem_task)
      expect(result).to eq('Itil::Problem')
    end

    it 'maps change_task to Itil::Change' do
      result = public_interface.send(:taskable_type, :change_task)
      expect(result).to eq('Itil::Change')
    end

    it 'maps ticket_task to Helpdesk::Ticket' do
      result = public_interface.send(:taskable_type, :ticket_task)
      expect(result).to eq('Helpdesk::Ticket')
    end

    it 'returns nil for unknown type' do
      result = public_interface.send(:taskable_type, :unknown_type)
      expect(result).to be_nil
    end
  end
end
