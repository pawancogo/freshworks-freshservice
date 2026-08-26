# frozen_string_literal: true
RSpec.describe Freshchat::AppIdValidator do

  let(:params) do
    {
      freshchat_account: {
        app_id: 'dummy_app_id',
        token: 'dummy_token'
      }
    }
  end

  describe '#call' do
    context 'In Staging' do
      context 'when app_id is valid in current pod' do
        it 'sets the domain' do
          allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('poduseast1')
          validator_double = double('Freshchat::Validator', call: 'luffy.freshchat.com')
          allow(Freshchat::Validator).to receive(:new).with(params: params.merge({region: 'poduseast1'})).and_return(validator_double)
          expect(Freshchat::AppIdValidator.new(params: params).call).to be true
        end
      end

      context 'when app_id is not valid in current_pod' do
        context 'when app_id is valid in differnt pod' do
          it 'sets the domain' do
            allow_any_instance_of(Freshchat::AppIdValidator).to receive(:all_region).and_return(%w[poduseast1 podeucentral1])
            allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('poduseast1')
            invalid_app_id_double = double('Freshchat::Validator', call: nil)
            valid_app_id_double = double('Freshchat::Validator', call: 'luffy.freshchat.com')
            allow(Freshchat::Validator).to receive(:new).with(params: params.merge({region: 'poduseast1'})).and_return(invalid_app_id_double)
            allow(Freshchat::Validator).to receive(:new).with(params: params.merge({region: 'podeucentral1'})).and_return(valid_app_id_double)
            expect(Freshchat::AppIdValidator.new(params: params).call).to be true
          end
        end

        context 'when app_id is not valid in differnt pod' do
          it 'does not set domain' do
            allow_any_instance_of(Freshchat::Validator).to receive(:call).and_return(nil)
            expect(Freshchat::AppIdValidator.new(params: params).call).to be false
          end
        end
      end
    end

    context 'In production' do
      context 'when app_id is valid in current pod' do
        it 'sets the domain' do
          allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('podeucentral1')
          app_id_valid_double = double('Freshchat::Validator', call: 'luffy.freshchat.com')
          allow(Freshchat::Validator).to receive(:new).with(params: params.merge({region: 'podeucentral1'})).and_return(app_id_valid_double)
          expect(Freshchat::AppIdValidator.new(params: params).call).to be true
        end
      end

      context 'when app_id is not valid in current_pod' do
        context 'when app_id is valid in differnt pod' do
          it 'sets the domain' do
            allow_any_instance_of(Freshchat::AppIdValidator).to receive(:all_region).and_return(%w[poduseast1 podeucentral1 podapsoutheast2 podapsouth1 podmecentral1])
            allow(PodConfig).to receive(:[]).with('CURRENT_POD').and_return('podeucentral1')
            invalid_app_id_double = double('Freshchat::Validator', call: false)
            valid_app_id_double = double('Freshchat::Validator', call: 'luffy.freshchat.com')
            allow(Freshchat::Validator).to receive(:new) do |params:|
              case params[:region]
              when 'podapsoutheast2', 'podapsouth1', 'podeucentral1', 'podmecentral1'
                invalid_app_id_double
              else
                valid_app_id_double
              end
            end
            expect(Freshchat::AppIdValidator.new(params: params).call).to be true
          end
        end

        context 'when app_id is not valid in differnt pod' do
          it 'does not set domain' do
            # allow_any_instance_of(Rails.env.class).to receive(:staging?).and_return(false)
            allow_any_instance_of(Freshchat::Validator).to receive(:call).and_return(false)
            expect(Freshchat::AppIdValidator.new(params: params).call).to be false
          end
        end
      end
    end
  end
end
