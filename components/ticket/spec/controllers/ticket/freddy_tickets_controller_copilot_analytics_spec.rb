# frozen_string_literal: true

require_relative '../../spec_helper'
require Rails.root.join('components/solution/spec/helpers/solution/articles_test_helper_methods.rb')

RSpec.describe Ticket::FreddyTicketsController, type: :controller, v2_controller: true do
  routes { Ticket::Engine.routes }
  include ControllerTestHelper
  include Ticket::TicketsTestHelper
  include WorkspaceHelper
  include Solution::ArticlesTestHelperMethods

  before { setup }

  def freddy_articles_by_score_pattern(ticket, article_ids, group_ids)
    {'ticket_id' => ticket.display_id, 'lang_id' => 'en', 'articles' => article_ids.map { |article_id| { 'id' => article_id, 'score' => rand(0..0.99).round(2) } }, 'groups' => group_ids.map { |group_id| { 'id' => group_id } } }
  end

  context 'Ticket Response Suggester' do
    context 'copilot analytics for solution_articles' do
      it 'should send copilot analytics' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        allow_any_instance_of(WorkspacePrivilege).to receive(:analytics_role_update).and_return(nil)
        test_tkt = create_ticket({status: 5})
        articles = []
        articles << get_published_article_with_approvals
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, articles.map(&:id), [])))

        expect(Freddy::CopilotReportsGenerate).to receive(:new).and_return(double(call: nil))

        get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
        expect(response.status).to eq(200)
      ensure
        articles.each(&:destroy) if articles
        stub_public_api
      end

      it 'does not send copilot analytics when the response has no articles after filtering' do
        stub_private_api
        allow_any_instance_of(Account).to receive(:response_suggester_enabled?).and_return(true)
        allow_any_instance_of(Account).to receive(:freddy_copilot_exception?).and_return(true)
        test_tkt = create_ticket({status: 5})
        allow_any_instance_of(MlServiceProxy).to receive(:call).and_return(Faraday::Response.new(status: 200, body: freddy_articles_by_score_pattern(test_tkt, [], [])))

        expect(Freddy::CopilotReportsGenerate).not_to receive(:new)

        get :solution_articles, construct_params({id: test_tkt.display_id, version: 'private'})
        expect(response.status).to eq(200)
        expect(JSON.parse(response.body)['articles']).to be_empty
      ensure
        stub_public_api
      end
    end
  end
end
