# frozen_string_literal: true
require_relative '../../spec_helper'

describe Itil::ProblemImpact do
  include Itil::ProblemHelper
  include PushToCentralHelper
  describe 'Problem Impact' do
    context 'create/update problem Impact' do
      it 'should have same uuid for search and central' do
        problem = create_problem
        generate_problem_impact(problem)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.fake! do
          problem.problem_impact.description = 'Updated description here'
          problem.save
          problem_update_search_uuid = SearchV2::SearchPoller.jobs.select { |job| job['args'][0]['uuid'].include?('problem_update') }[0]['args'][0]['uuid']
          problem_update_central_payload = central_v2_payload('problem_update')[:payload]
          expect(problem_update_central_payload[:uuid]).to eq(problem_update_search_uuid)
        end
      end
    end
  end
end
