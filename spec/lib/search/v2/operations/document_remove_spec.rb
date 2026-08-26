# frozen_string_literal: true
require 'spec_helper'

RSpec.describe Search::V2::Operations::DocumentRemove do
  include Ticket::TicketsTestHelper
  include Itil::ChangeHelper
  include Itil::ProblemHelper
  include Itil::ReleaseHelper

  class Response
    attr_accessor :code, :body, :status

    def initialize(code = 200, body = {}, status = 200)
      @code = code
      @body = body
      @status = status
    end
  end

  it 'should delete ticket on search using search delete v2 API' do
    ticket = create_ticket
    ticket.update(deleted: true)
    args = { 'document_id' => ticket.id, 'account_id' => @account.id, 'klass_name' => 'Helpdesk::Ticket', 'type' => 'ticket', 'action' => 'destroy', 'count_document' => 'ticketanalytics', 'version' => (Time.zone.now.to_f * 1000000).ceil, 'uuid' => 'df7d575e0d1c11ef8410367ddae01376-ticket_destroy' }
    remove_object = Search::V2::Operations::DocumentRemove.new(args)
    req_client = Response.new(204, '', 204)
    allow_any_instance_of(SearchService::Client).to(receive(:delete_object_v2).and_return(SearchService::Response.new(req_client)))
    response = remove_object.perform
    expect(response.code).to eq(204)
  end

  it 'should delete problem on search using search delete v2 API' do
    problem = create_problem
    problem.update(deleted: true)
    args = { document_id: problem.id, account_id: @account.id, klass_name: 'Itil::Problem', type: 'problem', action: 'destroy', count_document: 'problemanalytics', version: (Time.zone.now.to_f * 1000000).ceil, uuid: 'df7d575e0d1c11ef8410367ddae01376-problem_destroy' }
    remove_object = Search::V2::Operations::DocumentRemove.new(args)
    req_client = Response.new(204, '', 204)
    allow_any_instance_of(SearchService::Client).to(receive(:delete_object_v2).and_return(SearchService::Response.new(req_client)))
    response = remove_object.perform
    expect(response.code).to eq(204)
  end

  it 'should delete change on search using search delete v2 API' do
    change = create_change
    change.update(deleted: true)
    args = { 'document_id' => change.id, 'account_id' => @account.id, 'klass_name' => 'Itil::Change', 'type' => 'change', 'action' => 'destroy', 'count_document' => 'changeanalytics', 'version' => (Time.zone.now.to_f * 1000000).ceil, 'uuid' => 'df7d575e0d1c11ef8410367ddae01376-change_destroy' }
    remove_object = Search::V2::Operations::DocumentRemove.new(args)
    req_client = Response.new(204, '', 204)
    allow_any_instance_of(SearchService::Client).to(receive(:delete_object_v2).and_return(SearchService::Response.new(req_client)))
    response = remove_object.perform
    expect(response.code).to eq(204)
  end

  it 'should delete release on search using search delete v2 API' do
    release = create_release
    release.update(deleted: true)
    args = { document_id: release.id, account_id: @account.id, klass_name: 'Itil::Release', type: 'release', action: 'destroy', count_document: 'releaseanalytics', version: (Time.zone.now.to_f * 1000000).ceil, uuid: 'df7d575e0d1c11ef8410367ddae01376-release_destroy' }
    remove_object = Search::V2::Operations::DocumentRemove.new(args)
    req_client = Response.new(204, '', 204)
    allow_any_instance_of(SearchService::Client).to(receive(:delete_object_v2).and_return(SearchService::Response.new(req_client)))
    response = remove_object.perform
    expect(response.code).to eq(204)
  end
end
