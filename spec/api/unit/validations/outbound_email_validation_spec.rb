require 'spec_helper'
RSpec.describe OutboundEmailValidation do
  include(EmailTestHelper)
  it "valid" do
    filter = OutboundEmailValidation.new(valid_outbound_params)
    expect(filter.valid?).to(eq(true))
  end
  it "invalid datatype" do
    filter = OutboundEmailValidation.new(invalid_datatype_params)
    expect(filter.valid?).to(eq(false))
    expect(filter.error_options).to(eq(:to => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String) }), :from => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Array) }), :cc => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String) }), :bcc => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String) }), :reply_to => ({ :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (String) }), :subject => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Array) }), :body => ({ :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Array) }), :agent_notification => ({ :expected_data_type => "Boolean", :prepend_msg => :input_received, :given_data_type => (Array) }), :placeholders => ({ :expected_data_type => "key/value pair", :prepend_msg => :input_received, :given_data_type => (Array) })))
  end
  it "invalid email" do
    filter = OutboundEmailValidation.new(invalid_email_params)
    expect(filter.valid?).to(eq(false))
    expect(filter.error_options).to(eq(:to => ({ :accepted => :"valid email address" }), :from => ({ :accepted => :"valid email address" }), :cc => ({ :accepted => :"valid email address" }), :bcc => ({ :accepted => :"valid email address" }), :reply_to => ({ :accepted => :"valid email address" })))
  end
  it "max plus email count" do
    allowed_count = ::Ticket::ApiTicketConstants.max_email_count
    filter = OutboundEmailValidation.new(invalid_max_email_params)
    expect(filter.valid?).to(eq(false))
    expect(filter.error_options).to(eq(:to => ({ :max_count => allowed_count, :current_count => max_plus_email_count, :element_type => :values, :min_count => 0 }), :cc => ({ :max_count => allowed_count, :current_count => max_plus_email_count, :element_type => :values, :min_count => 0 }), :bcc => ({ :max_count => allowed_count, :current_count => max_plus_email_count, :element_type => :values, :min_count => 0 }), :reply_to => ({ :max_count => allowed_count, :current_count => max_plus_email_count, :element_type => :values, :min_count => 0 })))
  end
  it "max plus string length" do
    input_hash = valid_outbound_params
    input_hash[:subject] = Faker::Lorem.characters(number: 300)
    input_hash[:body] = Faker::Lorem.characters(number: 65555)
    filter = OutboundEmailValidation.new(input_hash)
    expect(filter.valid?).to(eq(false))
    expect(filter.error_options[:subject]).to(eq(:max_count => (ApiConstants::MAX_LENGTH_STRING), :current_count => 300, :element_type => :characters, :min_count => 0))
    expect(filter.error_options[:body]).to(eq(:max_count => (ApiConstants::MAX_LENGTH_TEXT), :current_count => 65555, :element_type => :characters, :min_count => 0))
  end
  it "mandatory params" do
    filter = OutboundEmailValidation.new({})
    expect(filter.valid?).to(eq(false))
    expect(filter.error_options).to(eq(:to => ({ :code => :missing_field })))
  end

  describe 'attachments' do
    context 'when an empty array is given' do
      it 'is valid' do
        response = described_class.new(valid_outbound_params.merge!(attachments: []))
        expect(response).to be_valid
      end
    end

    context 'when an array with empty hash is given' do
      it 'is invalid' do
        response = described_class.new(valid_outbound_params.merge!(attachments: [{}]))
        expect(response).not_to be_valid
        error_hash = response.error_options
        expect(error_hash[:attachments]).to eq({expected_data_type: String, code: :missing_field, nested_field: '[0].name'})
      end
    end

    context 'when an array with invalid hash is given' do
      context 'when invalid key is given' do
        it 'is invalid' do
          response = described_class.new(valid_outbound_params.merge!(attachments: [{ dummy: Faker::Lorem.word }]))
          expect(response).not_to be_valid
          error_hash = response.error_options
          expect(error_hash[:attachments]).to eq({expected_data_type: String, code: :missing_field, nested_field: '[0].name'})
        end
      end

      context 'when name is missing' do
        it 'is invalid' do
          response = described_class.new(valid_outbound_params.merge!(attachments: [{ content: Faker::Lorem.word, content_type: Faker::Lorem.word }]))
          expect(response).not_to be_valid
          error_hash = response.error_options
          expect(error_hash[:attachments]).to eq({expected_data_type: String, code: :missing_field, nested_field: '[0].name'})
        end
      end

      context 'when content is missing' do
        it 'is invalid' do
          response = described_class.new(valid_outbound_params.merge!(attachments: [{ name: Faker::Lorem.word, content_type: Faker::Lorem.word }]))
          expect(response).not_to be_valid
          error_hash = response.error_options
          expect(error_hash[:attachments]).to eq({expected_data_type: String, code: :missing_field, nested_field: '[0].content'})
        end
      end

      context 'when content_type is missing' do
        it 'is invalid' do
          response = described_class.new(valid_outbound_params.merge!(attachments: [{ name: Faker::Lorem.word, content: Faker::Lorem.word }]))
          expect(response).not_to be_valid
          error_hash = response.error_options
          expect(error_hash[:attachments]).to eq({expected_data_type: String, code: :missing_field, nested_field: '[0].content_type'})
        end
      end

      context 'when length of name is greater than max length' do
        it 'is invalid' do
          response = described_class.new(valid_outbound_params.merge!(attachments: [{ name: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING + 1), content: Faker::Lorem.word, content_type: Faker::Lorem.word }]))
          expect(response).not_to be_valid
          error_hash = response.error_options
          expect(error_hash[:attachments]).to eq({max_count: ApiConstants::MAX_LENGTH_STRING, current_count: ApiConstants::MAX_LENGTH_STRING + 1, element_type: :characters, min_count: 0, nested_field: '[0].name'})
        end
      end

      context 'when length of content_type is greater than max length' do
        it 'is invalid' do
          response = described_class.new(valid_outbound_params.merge!(attachments: [{ name: Faker::Lorem.word, content: Faker::Lorem.word, content_type: Faker::Lorem.characters(number: ApiConstants::MAX_LENGTH_STRING + 1) }]))
          expect(response).not_to be_valid
          error_hash = response.error_options
          expect(error_hash[:attachments]).to eq({max_count: ApiConstants::MAX_LENGTH_STRING, current_count: ApiConstants::MAX_LENGTH_STRING + 1, element_type: :characters, min_count: 0, nested_field: '[0].content_type'})
        end
      end
    end

    context 'when an array with valid hash is given' do
      it 'is valid' do
        response = described_class.new(valid_outbound_params.merge!(attachments: [{ name: Faker::Lorem.word, content: Faker::Lorem.word, content_type: Faker::Lorem.word }]))
        expect(response).to be_valid
      end
    end
  end
end
