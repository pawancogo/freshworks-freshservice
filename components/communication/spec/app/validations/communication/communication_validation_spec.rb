# frozen_string_literal: true

RSpec.describe Communication::CommunicationValidation, type: :model do
  describe 'validators' do
    let(:params) do
      {
        subject: Faker::Lorem.word,
        message: Faker::Lorem.word,
        sender_email: Faker::Internet.email,
        sender_id: Faker::Number.number(digits: 8).to_i,
        channels: [{
          channel_type: 'email',
          notifiers: [{
            type: 3,
            id: Faker::Number.number(digits: 8).to_i,
            address: Faker::Internet.email
          }]
        }]
      }
    end

    let(:notifier_types) { Communication::Constants::NOTIFIER_TYPES_BY_NAME }

    context 'when channels is not present' do
      it 'fails validator' do
        validator = described_class.new(params.except(:channels))
        expect(validator.valid?).to be_falsey
        expect(validator.errors).to be_of_kind(:channels, :missing_field)
      end
    end

    context 'when channels is not a list' do
      it 'fails validator' do
        params[:channels] = Faker::Lorem.word
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when notifiers is not present' do
      it 'validates validator' do
        params[:channels] = [{ channel_type: 'email' }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when notifiers is an empty list' do
      it 'validates validator' do
        params[:channels] = [{ channel_type: 'email', notifiers: [] }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when notifiers list exceeds max number' do
      it 'validates validator' do
        params[:channels] = [{
           channel_type: 'email',
           notifiers: Array.new(Communication::Constants::MAX_NOTIFIERS + 1) { {type: notifier_types['email'], address: Faker::Internet.email } }
         }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when notifiers is not a list of hashes' do
      it 'validates validator' do
        params[:channels] = [{ channel_type: 'email', notifiers: [Faker::Number.number(digits: 8).to_i] }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when notifiers contains invalid id' do
      it 'fails validator' do
        params[:channels] = [{ channel_type: 'email', notifiers: [{ id: Faker::Number.number(digits: 8).to_i } ]}]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when notifiers contains an invalid type' do
      it 'fails validator' do
        params[:channels] = [{ channel_type: 'email', notifiers: [{ type: 'invalid-type' }] }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when notifiers contains an invalid address' do
      it 'fails validator' do
        params[:channels] = [{ channel_type: 'email', notifiers: [{ type: notifier_types['email'], address: Faker::Number.number(digits: 8).to_i }] }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when type is email' do
      context 'when address contains invalid email string' do
        it 'fails validator' do
          params[:channels] = [{ channel_type: 'email', notifiers: [{type: notifier_types['email'], address: Faker::Lorem.word}] }]
          validator = described_class.new(params)
          expect(validator.valid?).to be_falsey
        end
      end
    end

    context 'when all attributes are valid' do
      it 'passes validator' do
        validator = described_class.new(params)
        expect(validator.valid?).to be_truthy
      end
    end

    context 'when sender_email contains invalid email string' do
      it 'fails validator' do
        params[:sender_email] = Faker::Lorem.word
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when additional keys are sent in channels' do
      it 'fails validator' do
        params[:channels] = [{ channel_type: 'email', random: Faker::Lorem.word, notifiers: [{ type: notifier_types['email'], address: Faker::Internet.email }] }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when additional keys are sent in notifiers' do
      it 'fails validator' do
        params[:channels] = [{ channel_type: 'email', notifiers: [{ random: Faker::Lorem.word, type: notifier_types['email'], address: Faker::Internet.email }] }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    context 'when address is not sent in notifiers when it is of email type' do
      it 'fails validator' do
        params[:channels] = [{ channel_type: 'email', notifiers: [{ type: notifier_types['email'] }] }]
        validator = described_class.new(params)
        expect(validator.valid?).to be_falsey
      end
    end

    describe '#validate_address_format' do
      context 'when notifiers is not present' do
        it 'validates validator' do
          params[:channels] = [{ channel_type: 'email' }]
          validator = described_class.new(params)
          expect(validator.valid?).to be_falsey
        end
      end

      context 'when notifier type is not email and address is not present' do
        it 'validates validator' do
          params[:channels] = [{ channel_type: 'email', notifiers: [{ type: notifier_types['agent_group'] }] }]
          validator = described_class.new(params)
          expect(validator.valid?).to be_truthy
        end
      end

      context 'when notifier type is not email and address is present in invalid format' do
        it 'validates validator' do
          params[:channels] = [{ channel_type: 'email', notifiers: [{ type: notifier_types['agent_group'], address: Faker::Lorem.word  }] }]
          validator = described_class.new(params)
          expect(validator.valid?).to be_falsey
        end
      end

      context 'when notifier type is email & address is valid' do
        it 'passes validator' do
          params[:channels] = [{ channel_type: 'email', notifiers: [type: notifier_types['email'], address: Faker::Internet.email ] }]
          validator = described_class.new(params)
          expect(validator.valid?).to be_truthy
        end
      end
    end
  end
end
