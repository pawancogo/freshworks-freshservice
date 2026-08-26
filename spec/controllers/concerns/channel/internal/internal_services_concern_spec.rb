# frozen_string_literal: true
require 'rails_helper'

RSpec.describe Channel::Internal::InternalServicesConcern, type: :controller do
  let(:dummy_controller_class) do
    Class.new do
      attr_accessor :params, :request

      def self.before_action(*args); end
      def self.skip_before_action(*args); end
      def render_error_and_return(error, status); end
    end
  end

  let(:controller_instance) do
    dummy_controller_class.include(Channel::Internal::InternalServicesConcern)
    instance = dummy_controller_class.new
    instance.params = {}
    instance.request = mock_request
    instance
  end

  let(:mock_request) { double('Request') }
  let(:mock_headers) { {} }

  before do
    allow(mock_request).to receive(:headers).and_return(mock_headers)

    # Mock RequestStore
    allow(RequestStore).to receive(:store).and_return({})

    # Mock Current
    allow(Current).to receive(:original_user=)
  end

  describe 'class methods' do
    describe '.assume_identity_before_action' do
      let(:test_class) do
        Class.new do
          def self.before_action(*args); end
          def self.skip_before_action(*args); end
        end
      end

      it 'calls before_action with set_assumed_user' do
        test_class.include(Channel::Internal::InternalServicesConcern)

        expect(test_class).to receive(:before_action).with(:set_assumed_user, {})
        test_class.assume_identity_before_action
      end

      it 'calls before_action with provided options' do
        test_class.include(Channel::Internal::InternalServicesConcern)

        options = { only: [:show, :index] }
        expect(test_class).to receive(:before_action).with(:set_assumed_user, options)
        test_class.assume_identity_before_action(options)
      end
    end
  end

  describe 'included behavior' do
    let(:fresh_dummy_class) do
      Class.new do
        def self.before_action(*args); end
        def self.skip_before_action(*args); end
      end
    end

    it 'skips required before_actions' do
      expect(fresh_dummy_class).to receive(:skip_before_action).with(:check_day_pass_usage_with_user_time_zone, :check_privilege, raise: false)

      fresh_dummy_class.include(Channel::Internal::InternalServicesConcern)
    end

    it 'adds set_channel_api before_action' do
      expect(fresh_dummy_class).to receive(:before_action).with(:set_channel_api)

      fresh_dummy_class.include(Channel::Internal::InternalServicesConcern)
    end
  end

  describe 'private methods' do
    describe '#set_assumed_user' do
      it 'sets Current.original_user from request headers' do
        original_user = 'test@example.com'
        mock_headers[Channel::Internal::DevopsChannelConstants::ORIGINAL_USER_HEADER] = original_user

        expect(Current).to receive(:original_user=).with(original_user)

        controller_instance.send(:set_assumed_user)
      end
    end

    describe '#set_channel_api' do
      it 'sets channel_api flag in RequestStore' do
        store = {}
        allow(RequestStore).to receive(:store).and_return(store)

        controller_instance.send(:set_channel_api)

        expect(store[:channel_api]).to be true
      end
    end

    describe '#validate_fetch_params' do
      it 'calls both validation methods' do
        expect(controller_instance).to receive(:validate_ids_param)
        expect(controller_instance).to receive(:validate_field_name_param)

        controller_instance.send(:validate_fetch_params)
      end
    end

    describe '#validate_ids_param' do
      context 'when ids param is blank' do
        it 'renders error for blank ids' do
          controller_instance.params = { ids: '' }

          expect(controller_instance).to receive(:render_error_and_return).with(:blank_ids, :bad_request)

          controller_instance.send(:validate_ids_param)
        end

        it 'renders error for nil ids' do
          controller_instance.params = {}

          expect(controller_instance).to receive(:render_error_and_return).with(:blank_ids, :bad_request)

          controller_instance.send(:validate_ids_param)
        end
      end

      context 'when ids contain blank values' do
        it 'renders error for ids with blank entries' do
          controller_instance.params = { ids: '1,2, ,4' }

          expect(controller_instance).to receive(:render_error_and_return).with(:invalid_ids, :bad_request)

          controller_instance.send(:validate_ids_param)
        end

        it 'renders error for ids with only spaces' do
          controller_instance.params = { ids: '1,2,   ,4' }

          expect(controller_instance).to receive(:render_error_and_return).with(:invalid_ids, :bad_request)

          controller_instance.send(:validate_ids_param)
        end
      end

      context 'when too many ids are provided' do
        it 'renders error for more than 20 ids' do
          ids = (1..21).to_a.join(',')
          controller_instance.params = { ids: ids }

          expect(controller_instance).to receive(:render_error_and_return).with(:too_many_ids, :bad_request)

          controller_instance.send(:validate_ids_param)
        end
      end

      context 'when ids are valid' do
        it 'does not render error for valid ids' do
          controller_instance.params = { ids: '1,2,3,4,5' }

          expect(controller_instance).not_to receive(:render_error_and_return)

          controller_instance.send(:validate_ids_param)
        end

        it 'handles exactly 20 ids' do
          ids = (1..20).to_a.join(',')
          controller_instance.params = { ids: ids }

          expect(controller_instance).not_to receive(:render_error_and_return)

          controller_instance.send(:validate_ids_param)
        end

        it 'trims whitespace from ids' do
          controller_instance.params = { ids: ' 1 , 2 , 3 ' }

          expect(controller_instance).not_to receive(:render_error_and_return)

          controller_instance.send(:validate_ids_param)
        end
      end
    end

    describe '#validate_field_name_param' do
      context 'when field_name is blank' do
        it 'renders error for blank field_name' do
          controller_instance.params = { field_name: '' }

          expect(controller_instance).to receive(:render_error_and_return).with(:invalid_field_name, :bad_request)

          controller_instance.send(:validate_field_name_param)
        end

        it 'renders error for nil field_name' do
          controller_instance.params = {}

          expect(controller_instance).to receive(:render_error_and_return).with(:invalid_field_name, :bad_request)

          controller_instance.send(:validate_field_name_param)
        end
      end

      context 'when field_name is invalid' do
        it 'renders error for invalid field_name' do
          controller_instance.params = { field_name: 'invalid_field' }

          expect(controller_instance).to receive(:render_error_and_return).with(:invalid_field_name, :bad_request)

          controller_instance.send(:validate_field_name_param)
        end

        it 'renders error for numeric field_name' do
          controller_instance.params = { field_name: '123' }

          expect(controller_instance).to receive(:render_error_and_return).with(:invalid_field_name, :bad_request)

          controller_instance.send(:validate_field_name_param)
        end
      end

      context 'when field_name is valid' do
        it 'does not render error for "id" field_name' do
          controller_instance.params = { field_name: 'id' }

          expect(controller_instance).not_to receive(:render_error_and_return)

          controller_instance.send(:validate_field_name_param)
        end

        it 'does not render error for "display_id" field_name' do
          controller_instance.params = { field_name: 'display_id' }

          expect(controller_instance).not_to receive(:render_error_and_return)

          controller_instance.send(:validate_field_name_param)
        end
      end
    end
  end

  describe 'integration tests' do
    context 'when using concern in a controller-like context' do
      it 'allows valid parameters to pass through validation' do
        controller_instance.params = {
          ids: '1,2,3',
          field_name: 'id'
        }

        expect(controller_instance).not_to receive(:render_error_and_return)

        controller_instance.send(:validate_fetch_params)
      end

      it 'properly sets up channel API context' do
        original_user = 'admin@example.com'
        mock_headers[Channel::Internal::DevopsChannelConstants::ORIGINAL_USER_HEADER] = original_user
        store = {}
        allow(RequestStore).to receive(:store).and_return(store)

        expect(Current).to receive(:original_user=).with(original_user)

        controller_instance.send(:set_assumed_user)
        controller_instance.send(:set_channel_api)

        expect(store[:channel_api]).to be true
      end
    end
  end
end
