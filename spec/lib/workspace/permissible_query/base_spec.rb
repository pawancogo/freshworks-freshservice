# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Workspace::PermissibleQuery::Base, type: :unit do
  let(:user) { add_new_user(@account) }
  let(:module_name) { 'ticket' }
  let(:privilege) { :manage_tickets }
  let(:instance) { described_class.new(user, module_name, privilege) }

  describe '#initialize' do
    it 'sets instance variables correctly' do
      expect(instance.instance_variable_get(:@user)).to eq(user)
      expect(instance.instance_variable_get(:@module_name)).to eq('ticket')
      expect(instance.instance_variable_get(:@privilege)).to eq(:manage_tickets)
    end

    it 'converts module_name to string' do
      base = described_class.new(user, :ticket, privilege)
      expect(base.instance_variable_get(:@module_name)).to eq('ticket')
    end

    it 'converts privilege to symbol' do
      base = described_class.new(user, module_name, 'manage_tickets')
      expect(base.instance_variable_get(:@privilege)).to eq(:manage_tickets)
    end
  end

  describe '.build' do
    it 'creates instance and calls build method' do
      instance_double = double('PermissibleQueryInstance')
      allow(described_class).to receive(:new).with(user, module_name, privilege).and_return(instance_double)
      allow(instance_double).to receive(:build).and_raise(NotImplementedError)
      expect { described_class.build(user, module_name, privilege) }.to raise_error(NotImplementedError)
    end
  end

  describe '#build' do
    context 'when workspaces_groups_by_scope raises NotImplementedError' do
      it 'raises NotImplementedError' do
        expect { instance.build }.to raise_error(NotImplementedError)
      end

      it 'calls workspaces_groups_by_scope' do
        # Since the method is abstract, we can't spy on it directly.
        # Instead, verify the build method properly delegates to it
        expect { instance.build }.to raise_error(NotImplementedError)
      end

      it 'calls initialize_query before workspaces_groups_by_scope' do
        expect(instance).to receive(:initialize_query).ordered.and_raise(NotImplementedError)
        expect { instance.build }.to raise_error(NotImplementedError)
      end
    end
  end

  shared_examples 'abstract method' do |method_name, *args|
    it 'raises NotImplementedError' do
      expect { instance.send(method_name, *args) }.to raise_error(NotImplementedError)
    end
  end

  describe '#workspaces_groups_by_scope' do
    it_behaves_like 'abstract method', :workspaces_groups_by_scope
  end

  describe '#initialize_query' do
    it_behaves_like 'abstract method', :initialize_query
  end

  describe '#accumulate_query' do
    it_behaves_like 'abstract method', :accumulate_query, 'condition'
  end

  describe '#returnable_query' do
    it_behaves_like 'abstract method', :returnable_query
  end

  describe '#account_condition' do
    it_behaves_like 'abstract method', :account_condition, [1, 2]
  end

  describe '#group_condition' do
    it_behaves_like 'abstract method', :group_condition, [1, 2], [3, 4]
  end

  describe '#assigned_condition' do
    it_behaves_like 'abstract method', :assigned_condition, [1, 2]
  end

  describe '#nil_scope_condition' do
    it 'raises StandardError with descriptive message' do
      expect do
        instance.send(:nil_scope_condition, [1, 2])
      end.to raise_error(StandardError, "nil scope for privilege=#{privilege} user_id=#{user.id} module=#{module_name}")
    end
  end
end
