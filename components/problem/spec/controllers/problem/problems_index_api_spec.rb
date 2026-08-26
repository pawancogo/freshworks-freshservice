# frozen_string_literal: true
require('sidekiq/testing')
require_relative '../../spec_helper'
module Problem
  RSpec.describe ProblemsController, type: :controller, v2_controller: true do
    routes { Problem::Engine.routes }

    include Problem::ProblemsApiHelper
    include Itil::ProblemHelper
    include ::Itil::AdminHelper

    before do
      setup
      Sidekiq::Worker.clear_all
    end

    def wrap_cname(params = {})
      { problem: params }
    end

    describe '#index' do
      context 'public' do
        it 'should return 400 with include params' do
          index_params = build_public_index_params(include: 'stats')
          get :index, params: controller_params(index_params, true)[:params]
          pattern = [bad_request_error_pattern('include', :invalid_field)]
          assert_response(400)
          match_json(pattern)
        end

        it 'should return 400 with invalid params' do
          index_params = build_public_index_params(filter_name: 'x')
          get(:index, controller_params(index_params, true))
          pattern = [bad_request_error_pattern('filter_name', :not_included, list: 'my_open,unassigned,closed,change_requested,deleted,all,known_error,monitored_by')]
          assert_response(400)
          match_json(pattern)
        end

        it 'should filter problems with valid filter params' do
          index_params = build_public_index_params(filter_name: 'all')
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end

        it 'should filter problems with monitored_by filter params' do
          index_params = build_public_index_params(filter_name: 'monitored_by')
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end

        it 'should filter problems with default filter' do
          index_params = build_public_index_params
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end

        it 'should filter deleted problems using default filter for deleted problems' do
          prb = create_problem
          prb.update(deleted: true)
          index_params = build_public_index_params(filter_name: 'deleted')
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].detect { |pro| pro['id'].eql?(prb.display_id) }['id']).to(eq(prb.display_id))
        end

        it 'should filter problems with requester id' do
          user = add_new_user(@account)
          prb = @account.problems.first
          prb.update(requester_id: user.id)
          index_params = build_public_index_params(requester_id: user.id)
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].first['requester_id']).to(eq(user.id))
        end

        it 'should filter problems with requester email' do
          user = add_new_user(@account)
          prb = @account.problems.first
          prb.update(requester_id: user.id)
          index_params = build_public_index_params(email: user.email)
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].first['requester_id']).to(eq(user.id))
        end

        it 'should fetch problems with filter and requester' do
          user = add_new_user(@account)
          prb = @account.problems.first
          prb.update(requester_id: user.id, status: 3)
          index_params = build_public_index_params(filter_name: 'my_open', requester_id: user.id)
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].size).to(eq(0))
          Itil::Problem.where(deleted: 0).first.update(requester_id: user.id, status: 1)
          index_params = build_public_index_params(filter_name: 'my_open', requester_id: user.id)
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].size).to(eq(1))
        end
      end
    end

    describe '#index' do
      context 'private' do
        it 'should sideload include for problems without requester include param' do
          index_params = build_private_index_params(include: 'department, group')
          set_authorization_nil
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
        end

        it 'should return 400 with invalid params private' do
          index_params = build_private_index_params(filter: 'x')
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(400)
        end

        it 'should return 400 with invalid params value private' do
          index_params = build_private_index_params(order_by: 12)
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(400)
        end

        it 'should filter problems with valid default filter params private' do
          index_params = build_private_index_params(filter: 'all')
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end

        it 'should filter problems with valid custom filter params private' do
          my_problems_filter = @account.problem_filters.find_by(name: 'My Problems', model_class_name: 'Itil::Problem')
          index_params = build_private_index_params(filter: my_problems_filter.id)
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end

        it 'should filter problems with custom field with name as deleted' do
          set_authorization_nil
          custom_nested_field = create_custom_field('problem', { field_type: 'nested_field', label: 'deleted' })
          prob = create_problem
          prob.custom_field.update("#{custom_nested_field.column_name}".to_sym => custom_nested_field.reload.choices.first[0])
          index_params = build_private_index_params(query_hash: [{ condition: 'deleted', operator: 'is', type: 'custom_field', value: custom_nested_field.reload.choices.first[0] }].to_json)
          get :index, params: controller_params(index_params, true)[:params]
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].size).to(eq(1))
          expect(response['problems'][0]['id']).to be_eql(prob.display_id)
        ensure
          custom_nested_field.destroy
        end

        it 'should filter problems with default filter private' do
          index_params = build_private_index_params
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end

        it 'should filter problems with deleted default filter private' do
          index_params = build_private_index_params(filter: 'deleted')
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end

        it 'should filter problems with requester filter private' do
          user = add_new_user(@account)
          prb = @account.problems.first
          prb.update(requester_id: user.id)
          index_params = build_private_index_params(requester_id: user.id)
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].first['requester_id']).to(eq(user.id))
        end

        it 'should filter problems with requester email private' do
          user = add_new_user(@account)
          prb = @account.problems.first
          prb.update(requester_id: user.id)
          index_params = build_private_index_params(email: user.email)
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].first['requester_id']).to(eq(user.id))
        end

        it 'should filter problems with filter and requester private' do
          user = add_new_user(@account)
          prb = @account.problems.first
          prb.update(requester_id: user.id, status: 3)
          index_params = build_private_index_params(filter: 'my_open', requester_id: user.id)
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].size).to(eq(0))
          Itil::Problem.where(deleted: 0).first.update(requester_id: user.id, status: 1)
          index_params = build_private_index_params(filter: 'my_open', requester_id: user.id)
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(response['problems'].size).to(eq(1))
        end

        it 'should filter problems with responder filter in query hash private' do
          prb = @account.problems.first
          prb.owner = @agent
          prb.save!
          index_params = build_private_index_params(query_hash: [{ condition: 'agent_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }].to_json)
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          prb_count = @account.problems.where(owner_id: @agent.id, deleted: false).count
          expect(prb_count).to(eq(response['problems'].size))
        end

        it 'should filter problems with department filter in query hash private' do
          dept = Itil::Department.create!({ name: Faker::Lorem.characters(number: 15) })
          prb = @account.problems.first
          prb.department = dept
          prb.save!
          index_params = build_private_index_params(query_hash: [{ condition: 'department_id', operator: 'is_in', type: 'default', value: ([dept.id.to_s]) }].to_json)
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          prb_count = @account.problems.where(department_id: dept.id, deleted: false).count
          expect(prb_count).to(eq(response['problems'].size))
        end

        it 'should fetch only count from es private' do
          index_params = build_private_index_params(only: 'count')
          prb_count = @account.problems.where(deleted: false).count
          allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return('total' => prb_count))
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(prb_count).to(eq(response['count']))
        end

        it 'should fetch only count from es for default filter private' do
          index_params = build_private_index_params(filter: 'deleted', only: 'count')
          prb_count = @account.problems.where(deleted: true).count
          allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return('total' => prb_count))
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(prb_count).to(eq(response['count']))
        end

        it 'should fetch only count from es for query hash filter private' do
          prb = @account.problems.first
          prb.owner = @agent
          prb.save!
          prb_count = @account.problems.where(owner_id: @agent.id, deleted: false).count
          allow_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to(receive(:fetch_count).and_return('total' => prb_count))
          index_params = build_private_index_params(only: 'count', query_hash: [{ condition: 'agent_id', operator: 'is_in', type: 'default', value: ([@agent.id.to_s]) }].to_json)
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(prb_count).to(eq(response['count']))
        end

        it 'should fetch only count from db when es fails private' do
          index_params = build_private_index_params(only: 'count')
          prb_count = @account.problems.where(deleted: false).count
          expect_any_instance_of(Dashboard::Widgets::SearchServiceTrendCount).to receive(:fetch_count).and_raise('all_problems')
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
          response = parse_response(@response.body)
          expect(prb_count).to(eq(response['count']))
        end

        it 'should filter problems without personalised columns private' do
          @agent.problem_personalised_columns_view.destroy if @agent.problem_personalised_columns_view
          set_authorization_nil
          get(:index, controller_params(build_private_index_params))
          assert_response(200)
        end

        it 'should filter problems with personalised columns private' do
          cols = { columns: { requester: 1 , ticket_subject: 2 , display_id: 2, department_name: 3, status: 4, category: 5, sub_category: 6, item_category: 7 }}
          if @agent.problem_personalised_columns_view.nil? || @agent.problem_personalised_columns_view.blank?
            @agent.problem_personalised_columns_view.new(data_set: cols).save
          else
            @agent.problem_personalised_columns_view.first.data_set = cols
            @agent.problem_personalised_columns_view.first.save
          end
          set_authorization_nil
          get(:index, controller_params(build_private_index_params))
          assert_response(200)
        end

        it 'should filter problems with personalised columns and custom fields private' do
          count = 0
          cols = @account.problem_fields.map(&:name).each_with_object({}) do |column, res|
            res[column] = count = (count + 1)
          end
          if @agent.problem_personalised_columns_view.nil? || @agent.problem_personalised_columns_view.blank?
            @agent.problem_personalised_columns_view.new(data_set: ({ columns: cols })).save
          else
            @agent.problem_personalised_columns_view.first.data_set = { columns: cols }
            @agent.problem_personalised_columns_view.first.save
          end
          set_authorization_nil
          get(:index, controller_params(build_private_index_params))
          assert_response(200)
        end

        it 'should return 400 with invalid include params private' do
          index_params = build_private_index_params(include: 'x, y, z')
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(400)
        end

        it 'should sideload include for problems with valid include params private' do
          index_params = build_private_index_params(include: 'agent, requester, department, group')
          set_authorization_nil
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end

        it 'should sideload include for problems with valid include params private' do
          index_params = build_private_index_params(include: 'requester')
          index_params.delete(:filter)
          get(:index, controller_params(index_params, true))
          assert_response(200)
        end
      end
    end

    private

    def set_authorization(access_token)
      ActionController::HttpAuthentication::Basic.encode_credentials(access_token, 'X')
    end

    def clear_custom_fields_and_cache
      clear_custom_fields
      @account.clear_problem_fields_from_cache
    end

    def clear_custom_fields
      @account.problem_fields.where('column_name IS NOT NULL').each(&:destroy)
    end
  end
end
