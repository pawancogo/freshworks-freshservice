# frozen_string_literal: true

RSpec.describe 'API Agent Query Filter', type: :request do
  include Integration::UserManagement::AgentApiHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { @account.account_managers.first }
  let(:headers) do
    { 'HTTP_COOKIE' => generate_cookie(admin_user) }
  end

  before { @account.make_current }

  # ═══════════════════════════════════════════════════════════════
  # VALIDATION TESTS — fail at AgentFilterValidation, no search
  # ═══════════════════════════════════════════════════════════════

  describe 'GET /api/_/agents (query validation errors)' do
    context 'with invalid query format' do
      it 'returns 400 when query string is empty', testID: '61648958' do
        list_agents(query: '', headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('Given query is invalid')
      end

      it 'returns 400 when query has invalid key/value format', testID: '61648959' do
        list_agents(query: 'firstname', headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('Given query is invalid')
      end

      it 'returns 400 when query has invalid operator', testID: '61648960' do
        list_agents(query: "first_name:>'TestName'", headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('Given query is invalid')
      end

      it 'returns 400 when query exceeds maximum characters', testID: '61648962' do
        list_agents(query: 'a' * 513, headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('it can have maximum of 512 characters')
      end

      it 'returns 400 when query has unsupported field', testID: '61648963' do
        list_agents(query: "primary_email:'test@test.com'", headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('Unexpected/invalid field in request')
      end
    end

    context 'with type-mismatch values' do
      it 'returns 400 when department_id is quoted string', testID: '61648982' do
        list_agents(query: "department_id:'999'", headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('It should be a/an Positive Integer')
      end

      it 'returns 400 when location_id is quoted string', testID: '61648994' do
        list_agents(query: "location_id:'999'", headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('It should be a/an Integer')
      end

      it 'returns 400 when reporting_manager_id is quoted string', testID: '61648998' do
        list_agents(query: "reporting_manager_id:'999'", headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('It should be a/an Positive Integer')
      end
    end

    context 'with invalid date format' do
      it 'returns 400 when created_at has invalid date format', testID: '61649005' do
        list_agents(query: "created_at:'09/02/23'", headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('combined date and time ISO8601')
      end

      it 'returns 400 when updated_at has invalid date format', testID: '61649006' do
        list_agents(query: "updated_at:'24/2/23'", headers: headers)

        expect(response).to have_http_status(:bad_request)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        json = parsed_response
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].first['code']).to eq('invalid_value')
        expect(json['errors'].first['message']).to include('combined date and time ISO8601')
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════
  # DB-FALLBACK SEARCH TESTS — ES stubbed, falls back to DB query
  # ═══════════════════════════════════════════════════════════════

  describe 'GET /api/_/agents (query search results via DB fallback)' do
    before_all do
      # Fixtures are read-only across all examples — build once to avoid per-example DB overhead.
      @account.make_current
      workspace = @account.workspaces.find_by(primary: true) || @account.workspaces.first
      ws_id = workspace.display_id
      sfx = SecureRandom.hex(4)

      @department_ids = Array.new(3) do |i|
        Itil::Department.insert({ account_id: @account.id, name: "TestDept_#{sfx}_#{i}", workspace_id: ws_id })
        Itil::Department.where(account_id: @account.id, name: "TestDept_#{sfx}_#{i}").pick(:id)
      end.sort

      @location_ids = Array.new(3) do |i|
        @account.cmdb_locations.create!(name: "TestLoc_#{sfx}_#{i}", workspace_id: ws_id).id
      end.sort

      @first_names   = ["Alpha_#{sfx}", "Beta !@\#$%^&*()_+#{sfx}", "Gamma_#{sfx}"]
      @last_names    = ["LastA_#{sfx}", "LastB !@\#$%^&*()_+#{sfx}", "LastC_#{sfx}"]
      @job_titles    = ["Manager_#{sfx}", "Engineer_#{sfx}", "Director_#{sfx}"]
      @test_emails   = ["alpha_#{sfx}@test.com", "beta_#{sfx}@test.com", "gamma_#{sfx}@test.com"]
      @work_phones   = ["100#{sfx}", "200#{sfx}", "300#{sfx}"]
      @mobile_phones = ["400#{sfx}", "500#{sfx}", "600#{sfx}"]

      @test_agents = Array.new(3) do |i|
        user = create(:user_agent,
                      name: @first_names[i],
                      string_uc02: @last_names[i],
                      email: @test_emails[i],
                      job_title: @job_titles[i],
                      phone: @work_phones[i],
                      mobile: @mobile_phones[i],
                      location_id: @location_ids[i])
        Itil::DepartmentUser.create!(user_id: user.id, department_id: @department_ids[i], account_id: @account.id)
        { 'id' => user.id, 'location_id' => @location_ids[i], 'department_ids' => [@department_ids[i]] }
      end

      null_user = create(:user_agent, phone: nil, mobile: nil, job_title: nil, location_id: nil)
      @null_agent = { 'id' => null_user.id }

      @deleted_first_name = "Deleted_#{sfx}"
      deleted_user = create(:user_agent, name: @deleted_first_name)
      deleted_user.update_columns(deleted: true)
    end

    before do
      # Stub ES per-example (RSpec doubles don't persist across examples).
      allow(Search::V2::QueryHandler).to receive(:new).and_wrap_original do |method, *args|
        instance = method.call(*args)
        allow(instance).to receive(:query_results).and_raise(StandardError.new('ES unavailable in test'))
        instance
      end
    end

    # ── Deleted agents ──

    context 'with deleted agents' do
      it 'does not return deleted agents in query results', testID: '61648964' do
        pending 'DB fallback does not add deleted:false filter (only ES appends this)'
        list_agents(query: "first_name:'#{@deleted_first_name}'", headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        expect(parsed_response['agents']).to be_empty
      end
    end

    # ── first_name queries ──

    context 'with first_name queries' do
      it 'filters by first_name with AND/OR operators', testID: %w[61648965 61648966] do
        q = "first_name:'#{@first_names[0]}' AND first_name:'#{@first_names[1]}' OR first_name:'#{@first_names[2]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['first_name']).to eq(@first_names[2])
      end

      it 'returns agent matching exact first_name', testID: '61648967' do
        list_agents(query: "first_name:'#{@first_names[1]}'", headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['first_name']).to eq(@first_names[1])
      end
    end

    # ── last_name queries ──

    context 'with last_name queries' do
      it 'filters by last_name with AND/OR operators', testID: %w[61648968 61648969] do
        q = "last_name:'#{@last_names[0]}' AND last_name:'#{@last_names[1]}' OR last_name:'#{@last_names[2]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['last_name']).to eq(@last_names[2])
      end

      it 'returns agent matching exact last_name', testID: '61648970' do
        list_agents(query: "last_name:'#{@last_names[1]}'", headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['last_name']).to eq(@last_names[1])
      end
    end

    # ── Combined first_name + last_name ──

    context 'with combined first_name and last_name queries' do
      it 'filters by first_name AND last_name with OR operator', testID: '61648971' do
        q = "first_name:'#{@first_names[2]}' and last_name:'#{@last_names[2]}' or first_name:'#{@first_names[1]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(2)
        expect(agents.map { |a| a['first_name'] }).to match_array([@first_names[2], @first_names[1]])
      end
    end

    # ── job_title queries ──

    context 'with job_title queries' do
      it 'returns agents with null job_title', testID: '61648972' do
        list_agents(query: 'job_title:null', headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agent_ids = parsed_response['agents'].map { |a| a['id'] }
        expect(agent_ids).to include(@null_agent['id'])
      end

      it 'filters by job_title with AND/OR operators', testID: %w[61648973 61648974] do
        q = "job_title:'#{@job_titles[2]}' and job_title:'#{@job_titles[1]}' or job_title:'#{@job_titles[0]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['job_title']).to eq(@job_titles[0])
      end

      it 'filters by first_name, last_name and job_title combined', testID: '61648975' do
        q = "(first_name:'#{@first_names[2]}' AND last_name:'#{@last_names[2]}') OR (job_title:'#{@job_titles[2]}')"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['job_title']).to eq(@job_titles[2])
      end
    end

    # ── email queries ──

    context 'with email queries' do
      it 'filters by email with AND/OR operators', testID: %w[61648976 61648977] do
        q = "email:'#{@test_emails[1]}' and email:'#{@test_emails[0]}' or email:'#{@test_emails[2]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['email']).to eq(@test_emails[2])
      end
    end

    # ── Combined default field queries ──

    context 'with combined default field queries' do
      it 'filters by first_name, last_name, job_title and email combined', testID: '61648978' do
        q = "(first_name:'#{@first_names[2]}' AND last_name:'#{@last_names[2]}') " \
            "OR (job_title:'#{@job_titles[0]}' AND email:'#{@test_emails[0]}')"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(2)
      end

      it 'filters by multiple fallback-compatible default fields combined', testID: '61648997' do
        q = "first_name:'#{@first_names[2]}' and last_name:'#{@last_names[2]}' " \
            "and job_title:'#{@job_titles[2]}' and email:'#{@test_emails[2]}' " \
            "and work_phone_number:'#{@work_phones[2]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['first_name']).to eq(@first_names[2])
      end

      it 'filters by all fallback-compatible default fields combined', testID: '61649002' do
        q = "first_name:'#{@first_names[0]}' and last_name:'#{@last_names[0]}' " \
            "and job_title:'#{@job_titles[0]}' and email:'#{@test_emails[0]}' " \
            "and work_phone_number:'#{@work_phones[0]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['first_name']).to eq(@first_names[0])
      end
    end

    # ── department_id queries ──

    context 'with department_id queries' do
      it 'returns agents filtered by department_id', testID: '61648981' do
        list_agents(query: "department_id:#{@department_ids[1]}", headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['department_ids']).to eq([@department_ids[1]])
      end

      it 'returns agents with null department_id', testID: '61648983' do
        pending 'DB fallback: null query on join-table field (itil_department_users) not supported'
        list_agents(query: 'department_id:null', headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agent_ids = parsed_response['agents'].map { |a| a['id'] }
        expect(agent_ids).to include(@null_agent['id'])
      end

      it 'filters by department_id with OR operator', testID: '61648984' do
        q = "department_id:#{@department_ids[1]} OR department_id:#{@department_ids[0]}"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(2)
        expect(agents.map { |a| a['department_ids'].first }).to match_array([@department_ids[1], @department_ids[0]])
      end

      it 'filters by department_id with AND/OR operators', testID: %w[61648985 61648986] do
        pending 'DB fallback: department_and_case? guard blocks multi-department AND queries'
        q = "department_id:#{@department_ids[1]} AND department_id:#{@department_ids[0]} OR department_id:#{@department_ids[2]}"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['department_ids']).to eq([@department_ids[2]])
      end

      it 'filters by department_id with range operators', testID: '61648987' do
        list_agents(query: "department_id:>#{@department_ids[2]}", headers: headers)
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        expect(parsed_response['agents'].count).to eq(0)
      end
    end

    # ── mobile_phone_number queries ──

    context 'with mobile_phone_number queries' do
      it 'returns agents with null mobile_phone_number', testID: '61648990' do
        list_agents(query: 'mobile_phone_number:null', headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agent_ids = parsed_response['agents'].map { |a| a['id'] }
        expect(agent_ids).to include(@null_agent['id'])
      end

      it 'filters by mobile_phone_number with AND/OR operators', testID: '61648991' do
        q = "mobile_phone_number:'#{@mobile_phones[1]}' OR mobile_phone_number:'#{@mobile_phones[2]}' " \
            "AND mobile_phone_number:'#{@mobile_phones[0]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['mobile_phone_number']).to eq(@mobile_phones[1])
      end
    end

    # ── work_phone_number queries ──

    context 'with work_phone_number queries' do
      it 'returns agents with null work_phone_number', testID: '61648992' do
        list_agents(query: 'work_phone_number:null', headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agent_ids = parsed_response['agents'].map { |a| a['id'] }
        expect(agent_ids).to include(@null_agent['id'])
      end

      it 'filters by work_phone_number with AND/OR operators', testID: '61648993' do
        q = "work_phone_number:'#{@work_phones[0]}' OR work_phone_number:'#{@work_phones[1]}' " \
            "AND work_phone_number:'#{@work_phones[2]}'"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['work_phone_number']).to eq(@work_phones[0])
      end
    end

    # ── location_id queries ──

    context 'with location_id queries' do
      it 'filters by location_id with AND/OR operators', testID: '61648995' do
        q = "location_id:#{@location_ids[1]} AND location_id:#{@location_ids[0]} OR location_id:#{@location_ids[2]}"
        list_agents(query: q, headers: headers)

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        agents = parsed_response['agents']
        expect(agents.count).to eq(1)
        expect(agents.first['location_id']).to eq(@location_ids[2])
      end

      it 'filters by location_id with range operators', testID: '61648996' do
        list_agents(query: "location_id:>#{@location_ids[2]}", headers: headers)
        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
        expect(parsed_response['agents'].count).to eq(0)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════
  # SUBSTRING QUERY VALIDATION TESTS
  # ═══════════════════════════════════════════════════════════════

  describe 'GET /api/_/agents (partial substring query validation)' do
    context 'with invalid substring query' do
      it 'validates unsupported fields, special-char values, and malformed syntax', testID: '61649033' do
        # Group 1: Queries with unsupported or malformed field names → 400
        invalid_field_queries = [
          "~[first_name|[last_name]|email|work_phone_number|mobile_phone_number]:'asd'",
          "~[primary_email]:'test'",
          "~[language]:'en'",
          "~[first_name|primary_email]:'test'",
          "~[first_name|last_name|primaryemail|name|work_phone_number|mobile_phone_number|primary_email]:'+91'",
          "~[first_name||last_name|secondary_emails|work_phone_number|mobile_phone_number]:'asd'"
        ]

        aggregate_failures 'invalid field queries' do
          invalid_field_queries.each do |q|
            list_agents(query: q, headers: headers)

            expect(response).to have_http_status(:bad_request),
              "Expected 400 for query #{q.inspect}, got #{response.status}"
            json = parsed_response
            expect(json['description']).to eq('Validation failed'),
              "Expected 'Validation failed' description for query #{q.inspect}"
            expect(json['errors'].first['message']).to include('invalid_field'),
              "Expected invalid_field error for query #{q.inspect}"
            expect(json['errors'].first['code']).to eq('invalid_value'),
              "Expected invalid_value code for query #{q.inspect}"
          end
        end

        # Group 2: Valid syntax with special-char values → 200 with empty results
        empty_result_queries = [
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number]:''obrien'",
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number]:'|'",
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number]:'&<>'",
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number]:'~'",
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number]:':'"
        ]

        aggregate_failures 'empty result queries' do
          empty_result_queries.each do |q|
            list_agents(query: q, headers: headers)

            expect(response).to have_http_status(:ok),
              "Expected 200 for query #{q.inspect}, got #{response.status}"
            expect(response.content_type).to eq(JsonResponseConstants::JSON_UTF8_CONTENT_TYPE)
            expect(parsed_response['agents'].count).to eq(0),
              "Expected 0 agents for query #{q.inspect}, got #{parsed_response['agents'].count}"
          end
        end

        # Group 3: Malformed bracket/quote/colon syntax → 400
        invalid_format_queries = [
          "~first_name|last_name|email|work_phone_number|mobile_phone_number]:'asd'",
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number:'asd'",
          "~first_name|last_name|email|work_phone_number|mobile_phone_number:'asd'",
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number]'asd'",
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number]:asd'",
          "~[first_name|last_name|email|work_phone_number|mobile_phone_number]:'asd",
          "~[first_name|last_name|email|:work_phone_number|mobile_phone_number]:'asd'"
        ]

        aggregate_failures 'invalid format queries' do
          invalid_format_queries.each do |q|
            list_agents(query: q, headers: headers)

            expect(response).to have_http_status(:bad_request),
              "Expected 400 for query #{q.inspect}, got #{response.status}"
            json = parsed_response
            expect(json['description']).to eq('Validation failed'),
              "Expected 'Validation failed' description for query #{q.inspect}"
            expect(json['errors'].first['message']).to eq('Invalid query format.'),
              "Expected 'Invalid query format.' for query #{q.inspect}"
            expect(json['errors'].first['code']).to eq('invalid_value'),
              "Expected invalid_value code for query #{q.inspect}"
          end
        end
      end
    end
  end
end
