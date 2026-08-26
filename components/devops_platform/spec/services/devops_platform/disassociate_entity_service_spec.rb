# frozen_string_literal: true

require_relative '../../spec_helper'
RSpec.describe DevopsPlatform::DisassociateEntityService do
  before_all do
    Account.current.users.first.make_current
  end

  def response_body
    {
      applied_action: 'disassociate',
      applied_entity: 'work_item',
      data: [
        {
          id: 141,
          url: 'https://azure.com/work-item/141'
        },
        {
          id: 142,
          url: 'https://azure.com/work-item/142'
        }
      ]
    }
  end

  let(:change) { Account.current.itil_changes.first }

  context 'when devops service returns success response' do
    context 'with expected payload' do
      it 'should create and push the payload to the central' do
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: response_body.to_json))
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          DevopsPlatform::DisassociateEntityService.new({ entity: change, entity_id: change.id }).call
          job = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].detect { |job| job['class'].eql?('FreshPipe') }
          expect(job).not_to be_nil
        end
      end
    end

    context 'with invalid payload' do
      it 'should log the error' do
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: response_body.merge({ applied_action: 'action' }).to_json))
        expect(Rails.logger).to receive(:error).with("Error occurred while pushing disassociation payload to central [{field: :applied_action, message: \"It should be one of these values: 'associate,disassociate'\", code: \"invalid_value\"}]").at_least(:once)
        DevopsPlatform::DisassociateEntityService.new({ entity: change, entity_id: change.id }).call
      end
    end

    context 'when response is not json' do
      it 'should do nothing' do
        allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: 'true'))
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          DevopsPlatform::DisassociateEntityService.new({ entity: change, entity_id: change.id }).call
          job = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].detect { |job| job['class'].eql?('FreshPipe') }
          expect(job).to be_nil
        end
      end
    end
  end

  context 'when devops service returns failed response' do
    it 'should do nothing' do
      allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 400, body: response_body.to_json))
      service = DevopsPlatform::DisassociateEntityService.new({ entity: change, entity_id: change.id })
      expect(service).not_to receive(:push_disassociation_to_central)
      service.call
    end
  end
end
