# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Freshid::V2::ExtensionsUpdate do
  let(:args) { { entity_class: 'user', payload: { meta: { user: { freshid_uuid: '12345' } }, data: { account_identifier: '123', product_user_id: '1', user_extensions: { helpdesk_agent: 0, user_role: 'admin' } } } } }
  let(:user) { instance_double('User', id: 1, freshid_uuid: '12345', user_role: 'admin', helpdesk_agent: false) }
  let(:handler_class) { class_double('Freshid::V2::Extensions::User::Requester').as_stubbed_const }
  let(:handler_instance) { instance_double('Freshid::V2::Extensions::User::Requester', meta: { user: { freshid_uuid: '12345' } }, payload: { account_identifier: '123', product_user_id: '1', user_extensions: { helpdesk_agent: 0, user_role: 'admin' } }) }

  describe '#perform' do
    it 'logs the start and end of the perform method' do
      allow(subject).to receive(:perform_update)
      expect(Rails.logger).to receive(:info).with("Freshid::V2::ExtensionsUpdate for #{args.inspect} Started")
      expect(Rails.logger).to receive(:info).with("Freshid::V2::ExtensionsUpdate for #{args.inspect} Ended")
      subject.perform(args)
    end

    context 'when arguments validation fails' do
      it 'logs an error and returns without performing update' do
        allow(subject).to receive(:validate_args).with(args).and_return(false)
        expect(subject).not_to receive(:perform_update)
        expect(Rails.logger).to receive(:error).with('Freshid::V2::ExtensionsUpdate - entity validation failed')
        expect(Rails.logger).to receive(:info).with(/Started/)
        expect(Rails.logger).to receive(:info).with(/Ended/)

        subject.perform(args)
      end
    end
  end

  describe '#get_extension_class' do
    it 'returns the correct extension class' do
      expect(subject.send(:get_extension_class, 'user')).to eq(Freshid::V2::Extensions::User::Requester)
    end

    it 'raises an error for an invalid extension class' do
      expect { subject.send(:get_extension_class, 'invalid_class') }.to raise_error(Freshid::V2::Extensions::FreshidExtensionError, 'Invalid extension class')
    end

    it 'handles different valid entity classes' do
      allow(Freshid::V2::Extensions).to receive(:const_get).with('User').and_return(Freshid::V2::Extensions::User)
      expect(subject.send(:get_extension_class, 'user')).to eq(Freshid::V2::Extensions::User::Requester)
    end
  end

  describe '#perform_update' do
    it 'calls update on the handler with the correct payload' do
      allow(subject).to receive(:get_extension_class).and_return(handler_class)
      allow(handler_class).to receive(:new).and_return(handler_instance)
      allow(handler_instance).to receive(:update).and_return(true)
      expect(handler_instance).to receive(:update).with(args[:payload][:data])
      subject.send(:perform_update, args)
    end

    it 'logs an error if an exception is raised' do
      allow(subject).to receive(:get_extension_class).and_raise(StandardError.new('Test error'))
      expect(Rails.logger).to receive(:info).with(/Error in Freshid::V2::ExtensionsUpdate for #{args.inspect} - Test error/)
      expect { subject.send(:perform_update, args) }.to raise_error
    end

    it 'handles successful update' do
      allow(subject).to receive(:get_extension_class).and_return(handler_class)
      allow(handler_class).to receive(:new).and_return(handler_instance)
      allow(handler_instance).to receive(:update).and_return(true)
      expect { subject.send(:perform_update, args) }.not_to raise_error
    end

    it 'handles failed update' do
      allow(subject).to receive(:get_extension_class).and_return(handler_class)
      allow(handler_class).to receive(:new).and_return(handler_instance)
      allow(handler_instance).to receive(:update).and_return(false)
      expect { subject.send(:perform_update, args) }.not_to raise_error
    end
  end

  describe '#validate_args' do
    context 'when entity_class is not in validation list' do
      let(:args) { { entity_class: 'Organization', entity_id: 1 } }

      it 'returns true without checking records' do
        expect(subject.send(:validate_args, args)).to be true
      end
    end

    context 'when entity_class is User' do
      let(:args) { { entity_class: 'User', entity_id: 1 } }
      let(:user) { instance_double('User') }

      before do
        allow(::User).to receive(:find).with(1).and_return(user)
      end

      context 'when user exists' do
        context 'when user is not deleted' do
          before { allow(user).to receive(:deleted?).and_return(false) }

          it 'returns true' do
            expect(subject.send(:validate_args, args)).to be true
          end
        end

        context 'when user is deleted' do
          before { allow(user).to receive(:deleted?).and_return(true) }

          it 'returns false' do
            expect(subject.send(:validate_args, args)).to be false
          end
        end
      end

      context 'when user does not exist' do
        before do
          allow(::User).to receive(:find).with(1).and_raise(ActiveRecord::RecordNotFound.new('User not found'))
          allow(Rails.logger).to receive(:error)
        end

        it 'logs error and returns false' do
          expect(Rails.logger).to receive(:error).with(/Record not found for User with ID 1/)
          expect(subject.send(:validate_args, args)).to be false
        end
      end
    end

    context 'when entity_class is Agent' do
      let(:args) { { entity_class: 'Agent', entity_id: 1 } }
      let(:agent) { instance_double('Agent') }
      let(:user) { instance_double('User') }

      context 'when agent exists' do
        before do
          allow(::Agent).to receive(:find).with(1).and_return(agent)
        end

        context 'when associated user exists' do
          before do
            allow(agent).to receive(:user).and_return(user)
          end

          context 'when user is not deleted' do
            before { allow(user).to receive(:deleted?).and_return(false) }

            it 'returns true' do
              expect(subject.send(:validate_args, args)).to be true
            end
          end

          context 'when user is deleted' do
            before { allow(user).to receive(:deleted?).and_return(true) }

            it 'returns false' do
              expect(subject.send(:validate_args, args)).to be false
            end
          end
        end

        context 'when associated user does not exist' do
          before do
            allow(agent).to receive(:user).and_return(nil)
            allow(Rails.logger).to receive(:error)
          end

          it 'raises RecordNotFound and returns false' do
            expect(Rails.logger).to receive(:error).with(/Record not found for Agent with ID 1/)
            expect(subject.send(:validate_args, args)).to be false
          end
        end
      end

      context 'when agent does not exist' do
        before do
          allow(::Agent).to receive(:find).with(1).and_raise(ActiveRecord::RecordNotFound.new('Agent not found'))
          allow(Rails.logger).to receive(:error)
        end

        it 'logs error and returns false' do
          expect(Rails.logger).to receive(:error).with(/Record not found for Agent with ID 1/)
          expect(subject.send(:validate_args, args)).to be false
        end
      end
    end

    context 'when entity_class is not in validation list' do
      let(:non_validated_classes) { %w[Account Portal] }

      it 'returns true without checking records for any non-validated class' do
        non_validated_classes.each do |entity_class|
          args = { entity_class: entity_class, entity_id: 1 }
          expect(subject.send(:validate_args, args)).to be true
        end
      end

      it 'does not attempt to perform any database lookups' do
        args = { entity_class: 'Organization', entity_id: 1 }
        expect(::User).not_to receive(:find)
        expect(::Agent).not_to receive(:find)
        subject.send(:validate_args, args)
      end
    end
  end
end
