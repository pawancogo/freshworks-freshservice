require_relative '../../spec_helper'

module Software
  RSpec.describe ApplicationsController, type: :controller, v2_controller: true do
    routes { Software::Engine.routes }

    include(Software::ApplicationsTestHelper)
    include(::Contract::ContractsTestHelper)
    include(Software::ApplicationInstallationsTestHelper)
    include(Software::ApplicationUsersTestHelper)
    include(::Catalog::ItemHelper)
    include(JsonPattern)
    include(::Itil::OthersRedis)
    include(::Cmdb::VendorHelper)
    before do
      setup
    end
    before_all do
      @account.features.contract.create
      @account.cmdb_application_form.destroy if @account.cmdb_application_form
      field_params = generate_form_fields
      sam_form = @account.build_cmdb_application_form(:fields => field_params)
      sam_form.name = "Test Software Form".freeze
      sam_form.module_id = FormService::Constants::FORM_MODULES[:cmdb_application]
      sam_form.save!
      create_itil_vendor
      Cmdb::Contract.destroy_all
      Cmdb::Application.destroy_all
      test_role = create_role(privilege_list: %w[view_alerts])
      ws_info = {
        workspace_info: [
          { workspace_id: Workspace.primary_workspace.display_id, observer_of: [], roles: [{ role_id: test_role.id }] }
        ]
      }
      @user = add_test_esm_agent(@account, ws_info)
    end

    def generate_form_fields
      field_params = [{ :name => "name", :label => "Name", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text], :default => true, :required => true }, { :name => "description", :label => "Description", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], :default => true, :required => false }, { :name => "status", :label => "Status", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], :default => true, :required => false }, { :name => "application_type", :label => "Type", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], :default => true, :required => true }, { :name => "manufacturer_id", :label => "Publisher", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], :default => true, :required => false }, { :name => "category_id", :label => "Category", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], :default => true, :required => false }, { :name => "user_id", :label => "Managed By", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown], :default => true, :required => false }, { :name => "notes", :label => "Notes", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], :default => true, :required => false }, { :name => "c_paragraph", :label => "Custom Notes", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph], :default => false, :custom => true, :column_type_blob => true, :required => false }, { :name => "c_number", :label => "Custom Number", :type => Cmdb::ApplicationFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number], :default => false, :custom => true, :required => false }]
      field_params.each do |field_param|
        field_param.merge!(:id => SecureRandom.hex(18))
      end
      field_params
    end
    def wrap_cname(params = {})
      { :application => params }
    end
    it("index") do
      get(:index, controller_params)
      assert_response(200)
    end
    it("index for applications count") do
      app_array = []
      10.times { (app_array << create_application) }
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].size).to(eq(10))
    end
    it("index for installation and user count") do
      app = create_application
      4.times { create_installation(:application => app) }
      5.times { create_app_user(:application => app) }
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].size).to(eq(1))
      expect(actual_response["applications"].first["installation_count"]).to(eq(4))
      expect(actual_response["applications"].first["user_count"]).to(eq(5))
    end
    it("index with no application private") do
      stub_private_api
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern([], true)
      expect(actual_response).to(eq(expected_response))
    end
    it("index with no application") do
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern
      expect(actual_response).to(eq(expected_response))
    end
    it("index for applications json structure private") do
      stub_private_api
      app = create_application(:name => "01_app")
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern([app], true)
      expect(actual_response['applications'][0]['user_count']).to(eq(expected_response['applications'][0]['user_count']))
      expect(actual_response['applications'][0]['manufacturer']).to(eq(expected_response['applications'][0]['manufacturer']))
    end
    it("index for applications json structure") do
      app = create_application(:name => "01_app")
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern([app])
      expect(actual_response['applications'][0]['name']).to(eq(expected_response['applications'][0]['name']))
      expect(actual_response['applications'][0]['additional_data']).to(eq(expected_response['applications'][0]['additional_data']))
    end
    it("index for insights enabled attribute") do
      app = create_application(:name => "01_app", :insights_enabled => false)
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern([app])
      expect(actual_response['applications'][0]['category']).to(eq(expected_response['applications'][0]['category']))
      expect(actual_response['applications'][0]['publisher_id']).to(eq(expected_response['applications'][0]['publisher_id']))
    end
    it("index for minimum usage threshold attribute") do
      app = create_application(:name => "01_app", :minimum_usage_threshold => 50)
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern([app])
      expect(actual_response['applications'][0]['managed_by_id']).to(eq(expected_response['applications'][0]['managed_by_id']))
      expect(actual_response['applications'][0]['publisher_id']).to(eq(expected_response['applications'][0]['publisher_id']))
    end
    it("index for sort name asc private") do
      stub_private_api
      app_array = []
      created_users = [] # Array to hold created users
      (1..3).each do |n|
        dummy_user = create_dummy_customer
        created_users << dummy_user # Store the user for later cleanup
        app = create_application(name: "#{n}_app", managed_by_id: dummy_user.id)
        (app_array << app)
      end
      expected_response = app_index_pattern(app_array, true)
      get(:index, controller_params)
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first).to(eq(expected_response["applications"].first))
    ensure
      # Cleanup: Delete the created user
      created_users.each(&:destroy)
    end
    it("index for sort name desc private") do
      stub_private_api
      app_array = []
      created_users = []
      (1..3).each do |n|
        dummy_user = create_dummy_customer
        created_users << dummy_user
        app = create_application(name: "#{n}_app", managed_by_id: dummy_user.id)
        (app_array << app)
      end
      expected_response = app_index_pattern(app_array, true)
      get(:index, controller_params(:order_by => "name", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first).to(eq(expected_response["applications"].last))
    ensure
      # Cleanup: Delete the created user
      created_users.each(&:destroy)
    end
    it("index for sort status asc private") do
      stub_private_api
      app_array = []
      (1..3).each do |n|
        app = create_application(:name => ("#{n}_app"), :status_id => Cmdb::Application::STATUS_CODES.key(:ignored))
        (app_array << app)
      end
      expected_response = app_index_pattern(app_array, true)
      app_array.first.update_attribute(:status_id, Cmdb::Application::STATUS_CODES.key(:restricted))
      get(:index, controller_params(:order_by => "status_id", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].first["id"]))
    end
    it("index for sort status desc private") do
      stub_private_api
      app_array = []
      (1..3).each do |n|
        app = create_application(:name => ("#{n}_app"), :status_id => Cmdb::Application::STATUS_CODES.key(:ignored))
        (app_array << app)
      end
      expected_response = app_index_pattern(app_array, true)
      app_array.first.update_attribute(:status_id, Cmdb::Application::STATUS_CODES.key(:managed))
      get(:index, controller_params(:order_by => "status_id", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].first["id"]))
    end
    it("index for sort category asc private") do
      stub_private_api
      app_array = []
      (1..3).each do |n|
        app_cat = create_category("#{n}_category")
        app = create_application(:name => ("#{n}_app"), :category_id => app_cat.id)
        (app_array << app)
      end
      expected_response = app_index_pattern(app_array, true)
      get(:index, controller_params(:order_by => "category", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].first["id"]))
    end
    it("index for sort category desc private") do
      stub_private_api
      app_array = []
      (1..3).each do |n|
        app_cat = create_category("#{n}_category")
        app = create_application(:name => ("#{n}_app"), :category_id => app_cat.id)
        (app_array << app)
      end
      expected_response = app_index_pattern(app_array, true)
      get(:index, controller_params(:order_by => "category", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].last["id"]))
    end
    it("index for sort manufacturer asc private") do
      stub_private_api
      app_array = []
      (1..3).each do |n|
        app_manufacturer = create_manufacturer("#{n}_manufacturer")
        app = create_application(:name => ("#{n}_app"), :manufacturer_id => app_manufacturer.id)
        (app_array << app)
      end
      expected_response = app_index_pattern(app_array, true)
      get(:index, controller_params(:order_by => "manufacturer", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].first["id"]))
    end
    it("index for sort manufacturer desc private") do
      stub_private_api
      app_array = []
      (1..3).each do |n|
        app_manufacturer = create_manufacturer("#{n}_manufacturer")
        app = create_application(:name => ("#{n}_app"), :manufacturer_id => app_manufacturer.id)
        (app_array << app)
      end
      expected_response = app_index_pattern(app_array, true)
      get(:index, controller_params(:order_by => "manufacturer", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(expected_response["applications"].last["id"]))
    end
    it("index for app type sort asc private") do
      stub_private_api
      app_array = []
      3.times do |i|
        (app_array << create_application(:name => ("app#{i}"), :application_type => ("#{(i + 1)}")))
      end
      get(:index, controller_params(:order_by => "application_type", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].first["id"]).to(eq(app_array[0].id))
      expect(actual_response["applications"].second["id"]).to(eq(app_array[2].id))
      expect(actual_response["applications"].third["id"]).to(eq(app_array[1].id))
    end
    it("index for app type sort desc private") do
      stub_private_api
      app_array = []
      3.times do |i|
        (app_array << create_application(:name => ("app#{i}"), :application_type => ("#{(i + 1)}")))
      end
      get(:index, controller_params(:order_by => "application_type", :order_type => "desc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["applications"].third["id"]).to(eq(app_array[0].id))
      expect(actual_response["applications"].second["id"]).to(eq(app_array[2].id))
      expect(actual_response["applications"].first["id"]).to(eq(app_array[1].id))
    end
    it("index for search private") do
      stub_private_api
      skip("search service not setup for CI")
      @account.enable_service_writes
      app_list = [["Visual studio", "IDE", "Microsoft Inc", Cmdb::Application::STATUS_CODES.key(:managed)], ["iTunes", "Media player", "Apple Inc", Cmdb::Application::STATUS_CODES.key(:ignored)], ["Windows Media player", "Media player", "Microsoft", Cmdb::Application::STATUS_CODES.key(:ignored)], ["Office 365", "Word processor", "Microsoft", Cmdb::Application::STATUS_CODES.key(:managed)]]
      app_list.each do |app|
        app_cat = find_or_create_category(app[1])
        app_manufacturer = find_or_create_manufacturer(app[2])
        create_application(:name => app[0], :status_id => app[3], :category_id => app_cat.id, :manufacturer_id => app_manufacturer.id)
      end
      get(:index, controller_params(:search_term => "microsoft"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(1).to(eq(actual_response["applications"].size))
      get(:index, controller_params(:search_term => "media"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(2).to(eq(actual_response["applications"].size))
      get(:index, controller_params(:search_term => "microsoft"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(3).to(eq(actual_response["applications"].size))
      get(:index, controller_params(:search_term => "microsoft", :filter => "%5B%7B%22condition%22%3A%22status_id%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22#managed%22%7D%5D"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(2).to(eq(actual_response["applications"].size))
      get(:index, controller_params(:search_term => "<microsoft inc>"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(1).to(eq(actual_response["applications"].size))
    end
    it("index for sort with invalid args private") do
      stub_private_api
      get(:index, controller_params(:order_by => "invalid_column", :order_type => "asc"))
      assert_response(400)
      match_json([bad_request_error_pattern("order_by", :not_included, :list => Software::ApplicationConstants::ORDER_BY.join(",")).stringify_keys])
      get(:index, controller_params(:order_by => "name", :order_type => "invalid"))
      assert_response(400)
      match_json([bad_request_error_pattern('order_type', :not_included, list: ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s }.uniq.join(',')).stringify_keys])
    end

    context 'Software index page sorting' do
      before do
        stub_private_api
      end

      it('index for installation and user count public API') do
        stub_public_api
        app = create_application
        4.times { create_installation(application: app) }
        5.times { create_app_user(application: app) }
        get(:index, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = app_index_pattern([app.reload], false)
        expect(actual_response['applications'][0]['user_count']).to(eq(expected_response['applications'][0]['user_count']))
        expect(actual_response['applications'][0]['manufacturer']).to(eq(expected_response['applications'][0]['manufacturer']))
      end

      it('index for installation and user count private API') do
        app = create_application
        4.times { create_installation(application: app) }
        5.times { create_app_user(application: app) }
        get(:index, controller_params)
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = app_index_pattern([app.reload], true)
        expect(actual_response['applications'][0]['user_count']).to(eq(expected_response['applications'][0]['user_count']))
        expect(actual_response['applications'][0]['manufacturer']).to(eq(expected_response['applications'][0]['manufacturer']))
      end

      it('index for sort users_count asc private') do
        app_array = []
        (1..3).each do |n|
          app = create_application(name: ("#{n}_app"))
          n.times { create_app_user(application: app) }
          (app_array << app)
        end
        expected_response = app_index_pattern(app_array, true)
        get(:index, controller_params(order_by: 'users_count', order_type: 'asc'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['applications'].first['id']).to(eq(expected_response['applications'].first['id']))
      end

      it('index for sort users_count desc private') do
        app_array = []
        (1..3).each do |n|
          app = create_application(name: ("#{n}_app"))
          n.times { create_app_user(application: app) }
          (app_array << app)
        end
        expected_response = app_index_pattern(app_array, true)
        get(:index, controller_params(order_by: 'users_count', order_type: 'desc'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['applications'].first['id']).to(eq(expected_response['applications'].last['id']))
      end

      it('index for sort installations_count asc private') do
        app_array = []
        (1..3).each do |n|
          app = create_application(name: ("#{n}_app"))
          n.times { create_installation(application: app) }
          (app_array << app)
        end
        expected_response = app_index_pattern(app_array, true)
        get(:index, controller_params(order_by: 'installations_count', order_type: 'asc'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['applications'].first['id']).to(eq(expected_response['applications'].first['id']))
      end

      it('index for sort installations_count desc private') do
        app_array = []
        (1..3).each do |n|
          app = create_application(name: ("#{n}_app"))
          n.times { create_installation(application: app) }
          (app_array << app)
        end
        expected_response = app_index_pattern(app_array, true)
        get(:index, controller_params(order_by: 'installations_count', order_type: 'desc'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['applications'].first['id']).to(eq(expected_response['applications'].last['id']))
      end

      it('index for sort contract_value asc private') do
        app_array = []
        (1..3).each do |i|
          app = create_application(name: ("#{i}_app"))
          i.times do
            contract = create_license(
              application_id: app.id,
              contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
              current_data_attributes: { cost: i.to_f }
            )
            contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
            contract.save!
          end
          (app_array << app)
        end
        expected_response = app_index_pattern(app_array, true)
        get(:index, controller_params(order_by: 'contract_value', order_type: 'asc'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['applications'].first['id']).to(eq(expected_response['applications'].first['id']))
      end

      it('index for sort contract_value desc private') do
        app_array = []
        (1..3).each do |i|
          app = create_application(name: ("#{i}_app"))
          i.times do
            contract = create_license(
              application_id: app.id,
              contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
              current_data_attributes: { cost: i.to_f }
            )
            contract.status = Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active]
            contract.save!
          end
          (app_array << app)
        end
        expected_response = app_index_pattern(app_array, true)
        get(:index, controller_params(order_by: 'contract_value', order_type: 'desc'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['applications'].first['id']).to(eq(expected_response['applications'].last['id']))
      end

      it('index for sort created_at asc private') do
        app_array = []
        (1..3).each do |n|
          app = create_application(name: ("#{n}_app"))
          app.created_at = Time.current + n.days
          app.save!
          (app_array << app)
        end
        expected_response = app_index_pattern(app_array, true)
        get(:index, controller_params(order_by: 'created_at', order_type: 'asc'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['applications'].first['id']).to(eq(expected_response['applications'].first['id']))
      end

      it('index for sort created_at desc private') do
        app_array = []
        (1..3).each do |n|
          app = create_application(name: ("#{n}_app"))
          app.created_at = Time.current + n.days
          app.save!
          (app_array << app)
        end
        expected_response = app_index_pattern(app_array, true)
        get(:index, controller_params(order_by: 'created_at', order_type: 'desc'))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response['applications'].first['id']).to(eq(expected_response['applications'].last['id']))
      end
    end

    it("index for include") do
      include_list = ["invalid_include"]
      get(:index, controller_params(:include => include_list.join(",")))
      assert_response(400)
      match_json([bad_request_error_pattern(:include, :invalid_field)])
    end
    it("index for pagination") do
      app_array = []
      (1..6).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app")))
      end
      per_page = 2
      [1, 2].each do |page_num|
        allow(controller).to receive(:per_page).and_return(per_page)
        get(:index, controller_params(:page => page_num))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response["applications"].first["id"]).to(eq(app_array[((page_num * per_page) - per_page)].id))
        expect(actual_response["applications"].last["id"]).to(eq(app_array[((page_num * per_page) - 1)].id))
      end
    end
    it("index for pagination with different page size") do
      app_array = []
      (1..10).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app")))
      end
      [1, 2].each do |page_num|
        [2, 3, 5].each do |per_page|
          get(:index, controller_params(:per_page => per_page, :page => page_num))
          assert_response(200)
          actual_response = parse_response(response.body)
          expect(actual_response["applications"].first["id"]).to(eq(app_array[((page_num * per_page) - per_page)].id))
          expect(actual_response["applications"].last["id"]).to(eq(app_array[((page_num * per_page) - 1)].id))
        end
      end
    end
    it("index for pagination with invalid args") do
      get(:index, controller_params(:per_page => "invalid", :page => "invalid"))
      match_json([bad_request_error_pattern("page", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value), bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100, :code => :invalid_value)])
      assert_response(400)
    end
    it("index for pagination with exceeding limit") do
      get(:index, controller_params(:per_page => 101))
      assert_response(400)
      match_json([bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100)])
    end
    it("index for total count") do
      app_array = []
      (1..3).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app")))
      end
      get(:index, controller_params(:version => "private"))
      assert_response(200)
      expect(response.headers["X-Total-Count"].to_i).to(eq(app_array.size))
    end
    it("index for default filter managed private") do
      stub_private_api
      app_array = []
      (1..3).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app"), :status_id => Cmdb::Application::STATUS_CODES.key(:managed)))
      end
      get(:index, controller_params(:filter => "%5B%7B%22condition%22%3A%22status_id%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22#managed%22%7D%5D"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern(app_array, true)
      expect(actual_response['applications'][0]['name']).to(eq(expected_response['applications'][0]['name']))
      expect(actual_response['applications'][0]['managed_by']).to(eq(expected_response['applications'][0]['managed_by']))
    end
    it("index for default filter ignored private") do
      stub_private_api
      app_array = []
      (1..3).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app"), :status_id => Cmdb::Application::STATUS_CODES.key(:ignored)))
      end
      get(:index, controller_params(:filter => "%5B%7B%22condition%22%3A%22status_id%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22#ignored%22%7D%5D"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern(app_array, true)
      expect(actual_response['applications'][0]['name']).to(eq(expected_response['applications'][0]['name']))
      expect(actual_response['applications'][0]['managed_by']).to(eq(expected_response['applications'][0]['managed_by']))
    end
    it("index for default filter restricted private") do
      stub_private_api
      app_array = []
      (1..3).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app"), :status_id => Cmdb::Application::STATUS_CODES.key(:restricted)))
      end
      get(:index, controller_params(:filter => "%5B%7B%22condition%22%3A%22status_id%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22#restricted%22%7D%5D"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern(app_array, true)
      expect(actual_response['applications'][0]['name']).to(eq(expected_response['applications'][0]['name']))
      expect(actual_response['applications'][0]['managed_by']).to(eq(expected_response['applications'][0]['managed_by']))
    end
    it("index for default filter multi status private") do
      stub_private_api
      get(:index, controller_params(:filter => "%5B%7B%22condition%22%3A%22status_id%22%2C%22operator%22%3A%22is_in%22%2C%22value%22%3A%22NULL%2Cneeds_review%22%7D%5D"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern([], true)
      expect(expected_response).to(eq(actual_response))
    end
    it("index for default invalid error filter private") do
      stub_private_api
      get(:index, controller_params(:filter => "%5B%7B%22condition%22%3A%22invalid_id%22%2C%22operator%22%3A%22is_in%22%2C%22value%22%3A%22#invalid%22%7D%5D"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_index_pattern([], true)
      expect(expected_response).to(eq(actual_response))
    end
    it("index for meta data private") do
      stub_private_api
      managed_apps_count = @account.cmdb_applications.where(:status_id => Cmdb::Application::STATUS_CODES.key(:managed)).count
      redis_key = Redis::RedisKeys.key(:saas_cost_insights, @account.id)
      get(:index, controller_params)
      assert_response(200)
      meta_response = parse_response(response.body)["meta"]
      expect(managed_apps_count).to(eq(meta_response["managed"]))
      current_spend = get_others_hash_key(redis_key, :current_spend)
      current_spend = current_spend.nil? ? (nil) : (current_spend.to_f)
      potential_savings = get_others_hash_key(redis_key, :potential_savings)
      potential_savings = potential_savings.nil? ? (nil) : (potential_savings.to_f)
      expect((meta_response["current_spend"] == current_spend)).to(be_truthy)
      expect((meta_response["potential_savings"] == potential_savings)).to(be_truthy)
      remove_others_redis_key(redis_key)
    end

    context 'when Software user search flag is enabled' do

      it('Should list sources in private API meta in managed status') do
        stub_private_api
        app_array = []
        src_array = []
        (1..3).to_a.each { |n| src_array << create_app_source("Intune#{n}") }
        (1..3).to_a.each { |n| app_array << create_application({name: "#{n.to_s.rjust(3, '0')}_app", status_id: Cmdb::Application::STATUS_CODES.key(:managed), source: src_array[n]}) }
        get :index, controller_params
        assert_response 200
        meta_response = parse_response(response.body)['meta']
        assert meta_response['source_list'].values == Cmdb::ApplicationSource.all.pluck(:name)
      end

      it('Should list sources in private API meta in ignored status') do
        stub_private_api
        app_array = []
        src_array = []
        (1..3).to_a.each { |n| src_array << create_app_source("Intune#{n}") }
        (1..3).to_a.each { |n| app_array << create_application({name: "#{n.to_s.rjust(3, '0')}_app", status_id: Cmdb::Application::STATUS_CODES.key(:ignored), source: src_array[n]}) }
        get :index, controller_params
        assert_response 200
        meta_response = parse_response(response.body)['meta']
        assert meta_response['source_list'].values == Cmdb::ApplicationSource.all.pluck(:name)
      end
    end

    it("index for potential savings metric") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      license = create_license(:application_id => app.id)
      redis_key = Redis::RedisKeys.key(:saas_cost_insights, @account.id)
      license.renewals.first.renewal_items.first.update_attribute(:item_count, 5)
      Sidekiq::Testing.inline! do
        SidekiqWorker.enqueue(ContractStatusUpdater, :account_id => @account.id)
      end
      get(:index, controller_params)
      assert_response(200)
      meta_response = parse_response(response.body)["meta"]
      potential_savings = calculate_potential_savings
      total_spend = calcualte_total_spend
      expect(potential_savings).to(eq(meta_response["potential_savings"]))
      expect(total_spend).to(eq(meta_response["current_spend"]))
      license.destroy
      remove_others_redis_key(redis_key)
    end
    it("index classified view meta private") do
      stub_private_api
      create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:discovered))
      discovered_apps_with_publisher_count = @account.cmdb_applications.where(:status_id => ([Cmdb::Application::STATUS_CODES.key(:discovered), nil])).where.not(:manufacturer_id => nil).count
      get(:index, controller_params(:discovered_view => true))
      assert_response(200)
      meta_response = parse_response(response.body)["meta"]
      expect(discovered_apps_with_publisher_count).to(eq(meta_response["discovered_with_publisher"]))
    end
    it("move discovered apps to in review private") do
      stub_private_api
      create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:discovered))
      app_ids_to_move = @account.cmdb_applications.where(:status_id => ([Cmdb::Application::STATUS_CODES.key(:discovered), nil])).where.not(:manufacturer_id => nil).ids
      Sidekiq::Testing.inline! do
        post(:move_discovered_apps_to_in_review, controller_params(:discovered_with_publisher => app_ids_to_move.size))
        assert_response(202)
        current_status = @account.cmdb_applications.where(:id => app_ids_to_move).pluck(:status_id).uniq
        expect(1).to(eq(current_status.size))
        expect(Cmdb::Application::STATUS_CODES.key(:in_review)).to(eq(current_status.first))
      end
    end
    it("show") do
      app = create_application
      get(:show, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_show_pattern(app)
      expect(actual_response['application']['name']).to(eq(expected_response['application']['name']))
      expect(actual_response['application']['managed_by']).to(eq(expected_response['application']['managed_by']))
    end
    it("show private") do
      stub_private_api
      app = create_application
      construct_licenses(app.id, 3)
      get(:show, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_show_pattern(app, true)
      expect(actual_response['application']['name']).to(eq(expected_response['application']['name']))
      expect(actual_response['application']['managed_by']).to(eq(expected_response['application']['managed_by']))
    end
    it("show with invalid id") do
      get(:show, controller_params(:id => "invalid"))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it("show for invalid args") do
      app = create_application
      invalid_fields = { :filter => "%5B%7B%22condition%22%3A%22status_id%22%2C%22operator%22%3A%22is%22%2C%22value%22%3A%22#invalid%22%7D%5D", :order_by => "dummy", :order_type => "dummy", :dummy => "dummy" }
      get(:show, controller_params(invalid_fields.merge(:id => app.id)))
      assert_response(400)
      bad_request_errors = []
      invalid_fields.keys.each do |field|
        (bad_request_errors << bad_request_error_pattern(field, :invalid_field))
      end
      match_json(bad_request_errors)
    end
    it("bulk update private") do
      stub_private_api
      app_array = []
      ids = []
      (1..3).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app"), :status_id => Cmdb::Application::STATUS_CODES.key(:managed)))
        (ids << app_array.last.id)
      end
      params_hash = { :ids => ids, :status_id => Cmdb::Application::STATUS_CODES.key(:ignored), :category => "TestCategory" }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(200)
      actual_response = parse_response(response.body)
      app_hash = { "succeeded" => app_array, "failed" => ([]) }
      expected_response = app_bulk_update_pattern(app_hash)
      expect(actual_response['applications']['name']).to(eq(expected_response['applications']['name']))
      expect(actual_response['applications']['managed_by']).to(eq(expected_response['applications']['managed_by']))
    end
    it("bulk update with status id private") do
      stub_private_api
      app_array = []
      ids = []
      (1..2).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app"), :status_id => Cmdb::Application::STATUS_CODES.key(:managed)))
        (ids << app_array.last.id)
      end
      params_hash = { :ids => ids, :status_id => Cmdb::Application::STATUS_CODES.key(:ignored) }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(200)
      actual_response = parse_response(response.body)
      app_hash = { "succeeded" => app_array, "failed" => ([]) }
      expected_response = app_bulk_update_pattern(app_hash)
      expect(actual_response['applications']['name']).to(eq(expected_response['applications']['name']))
      expect(actual_response['applications']['managed_by']).to(eq(expected_response['applications']['managed_by']))
    end
    it("bulk update with category private") do
      stub_private_api
      app_array = []
      ids = []
      (1..2).to_a.each do |n|
        (app_array << create_application(:name => ("#{n.to_s.rjust(3, "0")}_app"), :status_id => Cmdb::Application::STATUS_CODES.key(:managed)))
        (ids << app_array.last.id)
      end
      params_hash = { :ids => ids, :category => "TestCategory" }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(200)
      actual_response = parse_response(response.body)
      app_hash = { "succeeded" => app_array, "failed" => ([]) }
      expected_response = app_bulk_update_pattern(app_hash)
      expect(actual_response['applications']['name']).to(eq(expected_response['applications']['name']))
      expect(actual_response['applications']['managed_by']).to(eq(expected_response['applications']['managed_by']))
    end
    it("bulk update with out ids") do
      params_hash = { :status_id => Cmdb::Application::STATUS_CODES.key(:managed) }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :missing_field)])
    end
    it("bulk update with more than 50 ids private") do
      stub_private_api
      ids = (1..52).to_a
      params_hash = { :ids => ids, :status_id => Cmdb::Application::STATUS_CODES.key(:managed) }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :"It should only contain elements that have maximum of 50 IDs")])
    end
    it("bulk update with restricted attribute") do
      ids = [1, 2]
      params_hash = { :ids => ids, :name => "TestName" }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :invalid_field)])
    end
    it("bulk update with invalid attribute") do
      ids = [1, 2]
      params_hash = { :ids => ids, :dummy => "dummy" }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(400)
      match_json([bad_request_error_pattern("dummy", :invalid_field)])
    end
    it("bulk update for multi status private") do
      stub_private_api
      app = create_application
      invalid_id = (Cmdb::Application.maximum(:id).to_i + 100)
      ids = [app.id, invalid_id]
      params_hash = { :ids => ids, :status_id => Cmdb::Application::STATUS_CODES.key(:managed) }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(207)
      actual_response = parse_response(response.body)
      invalid_app_hash = construct_invalid_app_id_hash(invalid_id)
      app_hash = { "succeeded" => ([app]), "failed" => ([invalid_app_hash]) }
      expected_response = app_bulk_update_pattern(app_hash)
      expect(actual_response['applications']['name']).to(eq(expected_response['applications']['name']))
      expect(actual_response['applications']['managed_by']).to(eq(expected_response['applications']['managed_by']))
    end
    it("bulk update for overall status 404 private") do
      stub_private_api
      ids = [1, 2]
      params_hash = { :ids => ids, :status_id => Cmdb::Application::STATUS_CODES.key(:managed) }
      put(:update, construct_params({ :id => "bulk" }, params_hash))
      assert_response(404)
      actual_response = parse_response(response.body)
      failed_array = ids.map { |invalid_id| construct_invalid_app_id_hash(invalid_id) }
      app_hash = { "succeeded" => ([]), "failed" => failed_array }
      expected_response = app_bulk_update_pattern(app_hash)
      expect(actual_response).to(eq(expected_response))
    end
    it("licenses json structure private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      contracts = construct_licenses(app.id, 3)
      expected_response = contract_pattern(app.id, contracts, true)
      expected_response["meta"] = construct_meta_hash(:licenses, contracts)
      get(:licenses, controller_params(:id => app.id, :order_type => :asc))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response).to(eq(expected_response))
    end
    it("licenses json structure") do
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      contracts = construct_licenses(app.id, 3)
      expected_response = contract_pattern(app.id, contracts)
      get(:licenses, controller_params(:id => app.id))
      actual_response = parse_response(response.body)
      expect(actual_response).to(eq(expected_response))
    end
    it("licenses default order by and order type private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3)
      (0..(expected_response.length - 1)).each do |i|
        expected_response[i].created_at = (Time.now + i.second)
        expected_response[i].save
      end
      get(:licenses, controller_params(:id => app.id))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.last["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by created at asc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3)
      (0..(expected_response.length - 1)).each do |i|
        expected_response[i].created_at = (Time.now + i.second)
        expected_response[i].save
      end
      get(:licenses, controller_params(:id => app.id, :order_type => :asc))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.first["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by name desc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3).sort_by { |item| item.name }
      get(:licenses, controller_params(:id => app.id, :order_by => :name))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.last["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by name asc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3).sort_by { |item| item.name }
      get(:licenses, controller_params(:id => app.id, :order_by => :name, :order_type => :asc))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.first["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by license type desc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3)
      get(:licenses, controller_params(:id => app.id, :order_by => :license_type))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.last["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by license type asc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3)
      get(:licenses, controller_params(:id => app.id, :order_by => :license_type, :order_type => :asc))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.first["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by license count desc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3, :license_type => Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume])
      get(:licenses, controller_params(:id => app.id, :order_by => :license_count))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.last["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by license count asc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3, :license_type => Contract::ContractConstants::LICENSE_TYPE_TOKEN_OPTIONS[:volume])
      get(:licenses, controller_params(:id => app.id, :order_by => :license_count, :order_type => :asc))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.first["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by expiry date desc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3)
      get(:licenses, controller_params(:id => app.id, :order_by => :expiry_date))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.last["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses order by expiry date asc private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      expected_response = construct_licenses(app.id, 3)
      get(:licenses, controller_params(:id => app.id, :order_by => :expiry_date, :order_type => :asc))
      assert_response(200)
      response_json = parse_response(response.body)["licenses"]
      expect(response_json.first["contract_id"]).to(eq(expected_response.first["contract_id"]))
    end
    it("licenses invalid order by private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      get(:licenses, controller_params(:id => app.id, :order_by => :invalid))
      assert_response(400)
      match_json([bad_request_error_pattern("order_by", :not_included, :list => Software::ApplicationConstants::LICENSES_ORDER_BY.join(","))])
    end
    it("licenses invalid order type private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      get(:licenses, controller_params(:id => app.id, :order_type => :invalid))
      assert_response(400)
      match_json([bad_request_error_pattern('order_type', :not_included, list: ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s }.uniq.join(','))])
    end
    it("licenses for pagination for default page size") do
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      construct_licenses(app.id, 31)
      get(:licenses, controller_params(:id => app.id))
      actual_response = parse_response(response.body)
      assert_response(200)
      expect(actual_response["licenses"].size).to(eq(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page]))
    end
    it("licenses to list only active contracts private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      contracts_arr = create_contract_with_diff_statuses(app)
      get(:licenses, controller_params(:id => app.id))
      actual_response = parse_response(response.body)
      assert_response(200)
      expect(actual_response["licenses"].size).to(eq(1))
    end
    it("licenses to list only active and available count more than zero private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      licenses = construct_licenses(app.id, 3)
      create_app_user(:application => app, :contract_id => licenses[0].id)
      get(:licenses, controller_params(:id => app.id, :only_available => true))
      actual_response = parse_response(response.body)
      assert_response(200)
      expect(actual_response["licenses"].size).to(eq(2))
    end
    it("licenses to list licenses which have unlimited count but not licenses which have zero count private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      license_with_one_license_count = construct_licenses(app.id, 1, :license_count => 1)
      unlimited_license = create_license(:application_id => app.id, :license_count => nil)
      unlimited_license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      create_app_user(:application => app, :contract_id => license_with_one_license_count[0].id)
      get(:licenses, controller_params(:id => app.id, :only_available => true))
      actual_response = parse_response(response.body)
      assert_response(200)
      expect(actual_response["licenses"].size).to(eq(1))
    end
    it("licenses to list all without considering available count private") do
      stub_private_api
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      licenses = construct_licenses(app.id, 2)
      unlimited_license = create_license(:application_id => app.id, :license_count => nil)
      unlimited_license.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      create_app_user(:application => app, :contract_id => licenses[0].id)
      get(:licenses, controller_params(:id => app.id))
      actual_response = parse_response(response.body)
      assert_response(200)
      expect(actual_response["licenses"].size).to(eq(3))
    end
    it("licenses for pagination for custom page size") do
      per_page = 2
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      construct_licenses(app.id, 3)
      get(:licenses, controller_params(:per_page => per_page, :id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["licenses"].size).to(eq(per_page))
    end
    it("installations") do
      app = create_application
      get(:installations, controller_params(:id => app.id))
      assert_response(200)
    end
    it("installations json structure") do
      app = create_application
      app_inst = create_installation(:application => app, :installed_date => "2022-07-27T01:00:00Z")
      get(:installations, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = installations_pattern_public([app_inst])
      expect(actual_response["installations"][0]["installation_date"]).to(eq("2022-07-27T00:00:00Z"))
      expect(expected_response).to(eq(actual_response))
    end
    it("installations with view ci") do
      begin
        (view_ci_role = create_role(:name => Faker::Name.name, :privilege_list => ([:view_ci]))
        view_ci_agent = add_test_agent(@account, :role => view_ci_role.id)
        create_session(view_ci_agent)
        stub_private_api
        app = create_application
        app_inst = create_installation(:application => app)
        get(:installations, controller_params(:id => app.id))
        actual_response = parse_response(response.body)
        expected_response = app_installations_pattern("installations", [app_inst], ["asset", "user", "department"])
        expect(expected_response).to(eq(actual_response))
        assert_response(200))
      ensure
        (view_ci_agent&.destroy
        view_ci_role&.destroy)
      end
    end
    it("installations without view ci") do
      begin
        (view_contract_role = create_role(:name => Faker::Name.name, :privilege_list => ([:view_contracts]))
        view_contract_agent = add_test_agent(@account, :role => view_contract_role.id)
        create_session(view_contract_agent)
        stub_private_api
        app = create_application
        get(:installations, controller_params(:id => app.id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure
        (view_contract_agent&.destroy
        view_contract_role&.destroy)
      end
    end
    it("installations count") do
      app = create_application
      app_instl_array = []
      (1..5).to_a.each do
        (app_instl_array << create_installation(:application => app))
      end
      get(:installations, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(5).to(eq(actual_response["installations"].count))
    end
    it("installations for pagination private") do
      stub_private_api
      app = create_application
      app_instl_array = []
      (1..6).to_a.each do
        (app_instl_array << create_installation(:application => app))
      end
      per_page = 2
      [1, 2].each do |page_num|
        allow(controller).to receive(:per_page).and_return(per_page)
        get(:installations, controller_params(:id => app.id, :page => page_num, :order_by => "created_at", :order_type => "asc"))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response["installations"].first["id"]).to(eq(app_instl_array[((page_num * per_page) - per_page)].id))
        expect(actual_response["installations"].last["id"]).to(eq(app_instl_array[((page_num * per_page) - 1)].id))
      end
    end
    it("installations for pagination with different page size private") do
      stub_private_api
      app = create_application
      app_instl_array = []
      (1..11).to_a.each do
        (app_instl_array << create_installation(:application => app))
      end
      per_page = 5
      [1, 2].each do |page_num|
        get(:installations, controller_params(:id => app.id, :per_page => per_page, :page => page_num, :order_by => "created_at", :order_type => "asc"))
        assert_response(200)
        actual_response = parse_response(response.body)
        expect(actual_response["installations"].first["id"]).to(eq(app_instl_array[((page_num * per_page) - per_page)].id))
        expect(actual_response["installations"].last["id"]).to(eq(app_instl_array[((page_num * per_page) - 1)].id))
      end
    end
    it("installations for installed date private") do
      stub_private_api
      app = create_application
      create_installation(:application => app, :installed_date => "2022-09-01T00:00:00Z")
      create_installation(:application => app, :installed_date => "2022-09-02T00:00:00Z")
      get(:installations, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      installed_dates = actual_response["installations"].map { |i| i["installed_date"] }
      expect(installed_dates).to contain_exactly("2022-09-01", "2022-09-02")
    end
    it("installations for pagination with invalid args") do
      app = create_application
      get(:installations, controller_params(:id => app.id, :per_page => "invalid", :page => "invalid"))
      match_json([bad_request_error_pattern("page", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value), bad_request_error_pattern("per_page", :per_page_invalid, :max_value => 100, :code => :invalid_value)])
      assert_response(400)
    end
    it("installations with invalid field") do
      app = create_application
      get(:installations, controller_params(:invalid => "invalid", :id => app.id))
      match_json([bad_request_error_pattern("invalid", :invalid_field)])
      assert_response(400)
    end
    it("installations for total count") do
      app = create_application
      app_instl_array = []
      (1..5).to_a.each do
        (app_instl_array << create_installation(:application => app))
      end
      get(:installations, controller_params(:version => "private", :id => app.id))
      assert_response(200)
      expect(response.headers["X-Total-Count"].to_i).to(eq(app_instl_array.size))
    end
    it("installations for associations private") do
      stub_private_api
      app = create_application
      user = add_new_user(@account)
      department = create_department
      user.departments = [department]
      app_instl_array = []
      (1..3).to_a.each do
        (app_instl_array << create_installation(:application => app, :user_id => user.id, :department_id => department.id))
      end
      include_list = ["asset", "user", "department"]
      get(:installations, controller_params(:id => app.id, :order_by => "created_at", :order_type => "asc"))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_installations_pattern("installations", app_instl_array, include_list)
      expected_response["meta"] = construct_meta_hash(:installations, app_instl_array)
      (1..3).each do |i|
        expect(expected_response["installations"][0]["id"]).to(eq(actual_response["installations"][0]["id"]))
        expect(expected_response["installations"][0]["user"]["id"]).to(eq(actual_response["installations"][0]["user"]["id"]))
        expect(expected_response["installations"][0]["department"]["id"]).to(eq(actual_response["installations"][0]["department"]["id"]))
        expect(expected_response["installations"][0]["asset"]["id"]).to(eq(actual_response["installations"][0]["asset"]["id"]))
      end
      user.destroy
      department.destroy
    end
    ["version", "installed_date", "asset", "user", "department"].each do |field|
      ["asc", "desc"].each do |order_type|
        define_method("test_private_installations_sort_for_#{field}_#{order_type}") do
          begin
            (stub_private_api
            app_instl_array, users_array, departments_array = [], [], []
            app = seed_data_to_sort_installations(app_instl_array, users_array, departments_array)
            instalations_json_array = app_installations_pattern("installations", app_instl_array)["installations"]
            instalations_json_array.reverse! if (order_type == "desc")
            sort_by(order_type, app.id, field, instalations_json_array))
          ensure
            (users_array.each { |user| user.destroy }
            departments_array.each { |dept| dept.destroy })
          end
        end
      end
    end
    def seed_data_to_sort_installations(app_instl_array, users_array, departments_array)
      app = create_application
      (1..3).to_a.each do |n|
        (departments_array << create_department("#{n}_department_#{Time.now.utc.to_i}"))
        (users_array << add_new_user(@account, :name => ("#{n}_user"), :department_users_attributes => ({ :department_id => departments_array.last.id })))
        date_val = (Time.zone.now + n.day)
        (app_instl_array << create_installation(:application => app, :user_id => users_array.last.id, :department_id => departments_array.last.id, :ci_name => ("#{n}_item"), :app_version => ("#{n}.1.11"), :installed_date => date_val, :created_at => date_val, :updated_at => date_val))
      end
      app
    end
    def sort_by(order_type, app_id, field, instalations_json_array)
      get(:installations, controller_params(:id => app_id, :order_by => field, :order_type => order_type))
      assert_response(200)
      actual_response = parse_response(response.body).dig("installations", 0, "id")
      expected_response = instalations_json_array.first["id"]
      assert_equal(expected_response, actual_response)
    end
    it("installations for sort with invalid args private") do
      stub_private_api
      app = create_application
      get(:installations, controller_params(:order_by => "invalid_column", :order_type => "invalid", :id => app.id))
      match_json([bad_request_error_pattern('order_by', :not_included, list: Software::ApplicationConstants::INSTALLATIONS_ORDER_BY.join(',')), bad_request_error_pattern('order_type', :not_included, list: ApiConstants::ORDER_TYPE.map { |ord_typ| ord_typ.to_s }.uniq.join(','))])
    end
    it("create with no mandatory fields") do
      post(:create, construct_params({}))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :missing_field, :code => :missing_field), bad_request_error_pattern("application_type", :missing_field, :code => :missing_field)])
    end
    it('should not create with created_at') do
      created_at = 1.month.ago.to_datetime
      post(:create, construct_params({created_at: created_at}))
      assert_response(400)
      match_json([bad_request_error_pattern(:created_at, :invalid_field, {code: 'invalid_field'}).stringify_keys!])
    end
    it('should create with created_at') do
      request.headers[::ApplicationConcern::MIGRATION_HEADER] = PARTNER_MIGRATION_CONFIG[:hdm_token]
      created_at = 1.month.ago.to_datetime
      name = Faker::Lorem.words(number: 3).join('')
      create_params = { created_at: created_at, name: name, description: Faker::Lorem.words(number: 10).join(''), category: ('cat' + Time.now.to_i.to_s), application_type: 'saas' }
      post(:create, construct_params(create_params))
      assert_response(201)
      actual_response = parse_response(response.body)
      expect(actual_response['application']['name']).to(eq(name))
      expect(actual_response['application']['created_at'].to_datetime.to_i).to(eq(created_at.to_i))
    end
    it("create with invalid field in request") do
      post(:create, construct_params(:invalid_field => "invalid_value"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_field", :invalid_field, :code => :invalid_field)])
    end
    it("create with non string name") do
      post(:create, construct_params(:name => 0, :application_type => "saas"))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("create with duplicate name") do
      app_name = create_application.name
      post(:create, construct_params(:name => app_name, :application_type => "saas"))
      assert_response(409)
      match_json([bad_request_error_pattern("name", :"It should be a unique value", :code => :duplicate_value)])
    end
    it("create with name exceeding char limit") do
      post(:create, construct_params(:name => ("a" * 257), :application_type => "saas"))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :too_long_too_short, :element_type => "characters", :current_count => 257, :min_count => 1, :max_count => (ApiConstants::MAX_LENGTH_STRING), :code => :invalid_value)])
    end
    it("create with non string app type") do
      post(:create, construct_params(:name => "chrome", :application_type => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("application_type", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("create with invalid app type") do
      post(:create, construct_params(:name => "chrome", :application_type => "sample"))
      assert_response(400)
      match_json([bad_request_error_pattern("application_type", :"It should be one of these values: 'desktop,saas,mobile'", :code => :invalid_value)])
    end
    it("create with invalid status") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :status => "sample"))
      assert_response(400)
      match_json([bad_request_error_pattern("status", :"It should be one of these values: 'restricted,ignored,managed,discovered,disabled,in review,needs review'", :code => :invalid_value)])
    end
    it("create with non string status") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :status => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("status", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("create with non string description") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :description => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("description", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("create with desc exceeding char limit") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :description => ("a" * 2001)))
      assert_response(400)
      match_json([bad_request_error_pattern("description", :"Has 2001 characters, it can have maximum of 2000 characters")])
    end
    it("create with non string notes") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :notes => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("notes", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("create with notes exceeding char limit") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :notes => ("a" * 2001)))
      assert_response(400)
      match_json([bad_request_error_pattern("notes", :"Has 2001 characters, it can have maximum of 2000 characters")])
    end
    it("create with invalid publisher id") do
      invalid_id = (@account.itil_vendors.last.id + 1)
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :publisher_id => invalid_id))
      assert_response(400)
      match_json([bad_request_error_pattern("publisher_id", invalid_id, :code => :invalid_value, :prepend_msg => "There is no publisher who corresponds to this ID: ")])
    end
    it("create with non integer publisher id") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :publisher_id => "1"))
      assert_response(400)
      match_json([bad_request_error_pattern("publisher_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :prepend_msg => :input_received, :given_data_type => (String))])
    end
    it("create with negative publisher id") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :publisher_id => -1))
      assert_response(400)
      match_json([bad_request_error_pattern("publisher_id", :"It should be of type Positive Integer", :code => :invalid_value)])
    end
    it("create with invalid managed by id") do
      invalid_id = (@account.users.last.id + Time.now.to_i)
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :managed_by_id => invalid_id))
      assert_response(400)
      match_json([bad_request_error_pattern("managed_by_id", invalid_id, :code => :invalid_value, :prepend_msg => "There is no user who corresponds to this ID: ")])
    end
    it("create with non integer managed by id") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :managed_by_id => "1"))
      assert_response(400)
      match_json([bad_request_error_pattern("managed_by_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :prepend_msg => :input_received, :given_data_type => (String))])
    end
    it("create with negative managed by id") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :managed_by_id => -1))
      assert_response(400)
      match_json([bad_request_error_pattern("managed_by_id", :"It should be of type Positive Integer", :code => :invalid_value)])
    end
    it("create with non string category") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :category => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("category", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("create with category exceeding char limit") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :category => ("a" * 257)))
      assert_response(400)
      match_json([bad_request_error_pattern("category", :"Has 257 characters, it can have maximum of 255 characters", :code => :invalid_value)])
    end
    it("create with non array sources") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :sources => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("sources", :datatype_mismatch, :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("create with more than 10 sources") do
      app_name = ("app" + Time.now.to_i.to_s)
      sources = []
      11.times { |i| (sources << "source_#{i}") }
      post(:create, construct_params(:name => app_name, :application_type => "saas", :sources => sources))
      assert_response(400)
      match_json([bad_request_error_pattern("sources", :"Sources can have maximum of 10 values", :code => :invalid_value)])
    end
    it("create with array of non string values as sources") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :sources => ([1])))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('sources', '[0]', :'It should be of type String', code: :datatype_mismatch)])
    end
    it("create with array of string exceeding char limit in sources") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :sources => ([("a" * 51)])))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('sources', '[0]', :too_long_too_short, element_type: 'characters', current_count: 51, min_count: 1, max_count: 50, code: :invalid_value)])
    end
    it("create by passing source which exceeds allowed char limit") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :source => ("a" * 51)))
      assert_response(400)
      match_json([bad_request_error_pattern("source", :too_long_too_short, :element_type => "characters", :current_count => 51, :min_count => 1, :max_count => 50, :code => :invalid_value)])
    end
    it("create by passing integer as source") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :source => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("source", :"The value provided is of type Integer.It should be of type String", :code => :datatype_mismatch)])
    end
    it("create by passing both source and sources") do
      post(:create, construct_params(:name => "chrome", :application_type => "saas", :source => ("desktop_" + Time.now.to_i.to_s), :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)])))
      assert_response(400)
      match_json([bad_request_error_pattern("source", :"Provide either source or sources", :code => :datatype_mismatch)])
    end
    it("create with single source as string") do
      create_params = { :name => Faker::Lorem.words(number: 3).join(""), :description => Faker::Lorem.words(number: 10).join(""), :category => ("cat" + Time.now.to_i.to_s), :notes => Faker::Lorem.words(number: 10).join(""), :status => "managed", :application_type => "saas", :source => ("desktop_" + Time.now.to_i.to_s), :publisher_id => @account.itil_vendors.first.id, :managed_by_id => @account.users.first.id }
      post(:create, construct_params(create_params))
      assert_response(201)
      app = @account.cmdb_applications.find_by(:name => create_params[:name])
      expect(app).to_not(be_nil)
      expected_response = app_show_pattern(app)
      actual_response = parse_response(response.body)
      expect(actual_response['application']['name']).to(eq(expected_response['application']['name']))
      expect(actual_response['application']['managed_by']).to(eq(expected_response['application']['managed_by']))
    end
    it("create without manage ci privilege") do
      begin
        (
        allow_any_instance_of(User).to receive(:privilege?).with(:manage_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).and_return(false)
        expect_any_instance_of(User).to receive(:privilege?).with(:manage_ci, nil, :options => ({ :workspace_id => nil, :account_level_access => false })).at_most(:once)
        post(:create, construct_params(:name => "chrome", :application_type => "saas"))
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

      end
    end
    it("create without cmdb featue") do
      begin
        (@account.features.cmdb.destroy
        @account.reload
        post(:create, construct_params(:name => "chrome", :application_type => "saas"))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        @account.features.cmdb.create
      end
    end
    it("create with multi source") do
      create_params = { :name => Faker::Lorem.words(number: 3).join(""), :application_type => "saas", :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]) }
      post(:create, construct_params(create_params))
      assert_response(201)
      actual_response = parse_response(response.body)
      expect(actual_response["application"]["sources"].length).to(eq(1))
      expect(actual_response["application"]["sources"]).to(eq([create_params[:sources].first]))
    end
    it("create") do
      create_params = { :name => Faker::Lorem.words(number: 3).join(""), :description => Faker::Lorem.words(number: 10).join(""), :category => ("cat" + Time.now.to_i.to_s), :notes => Faker::Lorem.words(number: 10).join(""), :status => "managed", :application_type => "saas", :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]), :publisher_id => @account.itil_vendors.first.id, :managed_by_id => @account.users.first.id }
      post(:create, construct_params(create_params))
      assert_response(201)
      app = @account.cmdb_applications.find_by(:name => create_params[:name])
      expect(app).to_not(be_nil)
      expected_response = app_show_pattern(app)
      actual_response = parse_response(response.body)
      expect(actual_response['application']['name']).to(eq(expected_response['application']['name']))
      expect(actual_response['application']['managed_by']).to(eq(expected_response['application']['managed_by']))
    end
    it("create for custom fields") do
      create_params = { :name => Faker::Lorem.words(number: 3).join(""), :description => Faker::Lorem.words(number: 10).join(""), :category => ("cat" + Time.now.to_i.to_s), :notes => Faker::Lorem.words(number: 10).join(""), :status => "managed", :application_type => "saas", :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]), :publisher_id => @account.itil_vendors.first.id, :managed_by_id => @account.users.first.id, :custom_field => ({ :c_number => Time.now.to_i, :c_paragraph => Faker::Lorem.words(number: 3).join("") }) }
      post(:create, construct_params(create_params))
      assert_response(201)
      app = @account.cmdb_applications.find_by(:name => create_params[:name])
      expect(app).to_not(be_nil)
      expected_response = app_show_pattern(app)
      actual_response = parse_response(response.body)
      expect(actual_response['application']['name']).to(eq(expected_response['application']['name']))
      expect(actual_response['application']['managed_by']).to(eq(expected_response['application']['managed_by']))
    end
    it("create failure for invalid custom fields") do
      create_params = { :name => Faker::Lorem.words(number: 3).join(""), :description => Faker::Lorem.words(number: 10).join(""), :category => ("cat" + Time.now.to_i.to_s), :notes => Faker::Lorem.words(number: 10).join(""), :status => "managed", :application_type => "saas", :sources => ([("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]), :publisher_id => @account.itil_vendors.first.id, :managed_by_id => @account.users.first.id, :custom_field => ({ :c_number_invalid => Time.now.to_i, :c_paragraph_invalid => Faker::Lorem.words(number: 3).join("") }) }
      post(:create, construct_params(create_params))
      assert_response(400)
      expect("Validation failed").to(eq(parse_response(response.body)["description"]))
    end
    it("create for existing sources and categories") do
      app_name = (Faker::Lorem.words(number: 3).join("") + Time.now.to_i.to_s)
      src = create_app_source(("Intune" + Time.now.to_i.to_s))
      category = create_category(("MS Suite" + Time.now.to_i.to_s))
      post(:create, construct_params(:name => app_name, :application_type => "desktop", :sources => ([src.value]), :category => category.name))
      app = @account.cmdb_applications.find_by(:name => app_name)
      assert_response(201)
      expect(app).to_not(be_nil)
      actual_response = parse_response(response.body)
      expect(app.application_category).to(eq(category))
      expect(app.sources.first).to(eq(src))
    end
    it("create without status") do
      app_name = (Faker::Lorem.words(number: 3).join("") + Time.now.to_i.to_s)
      post(:create, construct_params(:name => app_name, :application_type => "desktop"))
      app = @account.cmdb_applications.find_by(:name => app_name)
      assert_response(201)
      expect(app).to_not(be_nil)
      expect(Cmdb::Application::STATUS_CODES.key(:discovered)).to(eq(app.status_id))
    end
    it("create with publisher name private") do
      stub_private_api
      publisher_name = ("test_create_with_publisher_name_private_publisher" + Time.now.to_i.to_s)
      app_name = ("test_create_with_publisher_name_private_app" + Time.now.to_i.to_s)
      post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :publisher_name => publisher_name, :version => "private"))
      assert_response(201)
      app = @account.cmdb_applications.find_by(:name => app_name)
      expect(app).to_not(be_nil)
      expect(publisher_name).to(eq(app.manufacturer_name))
    end
    it("create with publisher name and default publisher id private") do
      stub_private_api
      publisher_name = ("test_create_with_publisher_name_and_default_publisher_id_private_publisher" + Time.now.to_i.to_s)
      app_name = ("test_create_with_publisher_name_and_default_publisher_id_private_app" + Time.now.to_i.to_s)
      post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :publisher_name => publisher_name, :publisher_id => -1, :version => "private"))
      assert_response(201)
      app = @account.cmdb_applications.find_by(:name => app_name)
      expect(app).to_not(be_nil)
      expect(publisher_name).to(eq(app.manufacturer_name))
    end
    it("create with publisher name for exisiting publisher private") do
      stub_private_api
      publisher = create_manufacturer(("test_create_with_publisher_name_for_exisiting_publisher_private_publisher" + Time.now.to_i.to_s))
      app_name = ("test_create_with_publisher_name_for_exisiting_publisher_private_app" + Time.now.to_i.to_s)
      post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :publisher_name => publisher.name, :version => "private"))
      assert_response(201)
      app = @account.cmdb_applications.find_by(:name => app_name)
      expect(app).to_not(be_nil)
      expect(publisher.name).to(eq(app.manufacturer_name))
    end
    it("create with invalid publisher name private") do
      stub_private_api
      publisher_name = ("p" * 257)
      post(:create, construct_params(:name => "test_create_with_invalid_publisher_name_private_app", :status => "managed", :application_type => "saas", :publisher_name => publisher_name, :version => "private"))
      assert_response(400)
      match_json([bad_request_error_pattern("publisher_name", :"Has 257 characters, it can have maximum of 255 characters", :code => :invalid_value)])
    end
    it("create with publisher name") do
      publisher_name = ("create_with_publisher_name_publisher" + Time.now.to_i.to_s)
      app_name = ("test_create_with_publisher_name_app" + Time.now.to_i.to_s)
      post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :publisher_name => publisher_name))
      assert_response(400)
      match_json([bad_request_error_pattern("publisher_name", :invalid_field, :code => :invalid_field)])
    end
    it("create with directory ref id") do
      app_name = ("test_create_ref_id" + Time.now.to_i.to_s)
      post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :directory_ref_id => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("directory_ref_id", :invalid_field, :code => :invalid_field)])
    end
    it("create with directory ref id private") do
      stub_private_api
      app_name = ("test_create_ref_id" + Time.now.to_i.to_s)
      post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :directory_ref_id => 1))
      assert_response(201)
      app = @account.cmdb_applications.find_by(:name => app_name)
      expect(app).to_not(be_nil)
      expect(1).to(eq(app.directory_ref_id))
    end
    it("create with invalid directory ref id private") do
      stub_private_api
      app_name = ("test_create_invalid_ref_id" + Time.now.to_i.to_s)
      post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :directory_ref_id => -2))
      assert_response(400)
      match_json([bad_request_error_pattern("directory_ref_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :code => :invalid_value)])
    end
    it("create with negative value for insights enabled private") do
      begin
        (@account.features.saas_app_management.create
        stub_private_api
        app_name = ("test_create_invalid_boolean" + Time.now.to_i.to_s)
        post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :insights_enabled => -1))
        assert_response(400)
        match_json([bad_request_error_pattern("insights_enabled", "The value provided is of type Integer.It should be of type Boolean", :code => :data_type_mismatch)]))
      ensure
        @account.features.saas_app_management.destroy
      end
    end
    it("create with string value for insights enabled") do
      begin
        (@account.features.saas_app_management.create
        app_name = ("test_create_invalid_boolean" + Time.now.to_i.to_s)
        post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :insights_enabled => "hello"))
        assert_response(400)
        match_json([bad_request_error_pattern("insights_enabled", "It should be of type Boolean", :code => :data_type_mismatch)]))
      ensure
        @account.features.saas_app_management.destroy
      end
    end
    it("create with value greater than 100 for minimum usage threshold") do
      begin
        (@account.features.saas_app_management.create
        app_name = ("test_create_invalid_boolean" + Time.now.to_i.to_s)
        post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :minimum_usage_threshold => 101))
        assert_response(400)
        match_json([bad_request_error_pattern("minimum_usage_threshold", "This field can only contain values between 0 and 100 inclusive", :code => :data_type_mismatch)]))
      ensure
        @account.features.saas_app_management.destroy
      end
    end
    it("create with value greater than 100 for minimum usage threshold private") do
      begin
        (@account.features.saas_app_management.create
        stub_private_api
        app_name = ("test_create_invalid_boolean" + Time.now.to_i.to_s)
        post(:create, construct_params(:name => app_name, :status => "managed", :application_type => "saas", :minimum_usage_threshold => -1))
        assert_response(400)
        match_json([bad_request_error_pattern("minimum_usage_threshold", "This field can only contain values between 0 and 100 inclusive", :code => :data_type_mismatch)]))
      ensure
        @account.features.saas_app_management.destroy
      end
    end

    it('should create in primary workspace if workspace_id is not passed in public API') do
      app_name = "test_create_primary_workspace_#{Time.now.to_i.to_s}"
      post(:create, construct_params(name: app_name, status: 'managed', application_type: 'saas'))
      assert_response(201)
      app = @account.cmdb_applications.find_by(name: app_name)
      expect(app).to_not(be_nil)
      expect(app.workspace_id).to eql(Workspace.primary_workspace.display_id)
    end

    it('should not create without workspace id in create params for private API') do
      stub_private_api
      app_name = "test_create_primary_workspace_private_api_#{Time.now.to_i.to_s}"
      post(:create, construct_params({ name: app_name, status: 'managed', application_type: 'saas' }, false, true))
      assert_response(400)
      resp_body = JSON.parse(response.body)
      expect(resp_body['description']).to eql('Validation failed')
      expect(resp_body['errors'][0]['field']).to eql('workspace_id')
      expect(resp_body['errors'][0]['message']).to eql('This field cannot be empty')
    end
    it("create with null additional fields") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => nil))
      assert_response(400)
      match_json([bad_request_error_pattern("additional_data", "The value provided is of type Null.It should be of type key/value pair", :code => :data_type_mismatch)])
    end
    it("create with invalid additional fields") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :invalid_field => ([]) })))
      assert_response(400)
      match_json([bad_request_error_pattern("additional_data", "Unpermitted Params. Only overview, graph_data, last_sync_date fields are permitted")])
    end
    it("create with invalid data type for additional fields") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ([1])))
      assert_response(400)
      match_json([bad_request_error_pattern("additional_data", "The value provided is of type Array.It should be of type key/value pair", :code => :data_type_mismatch)])
    end
    it("create with invalid data type for overview sync date and graph") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ({}), :graph_data => ({}), :last_sync_date => ([]) })))
      assert_response(400)
      match_json([bad_request_error_pattern("overview", "The value provided is of type key/value pair.It should be of type Array", :code => :data_type_mismatch), bad_request_error_pattern("graph_data", "The value provided is of type key/value pair.It should be of type Array", :code => :data_type_mismatch), bad_request_error_pattern("last_sync_date", "It should be a valid date in the 'combined date and time ISO8601' format")])
    end
    it("create with more no of overview and graph data") do
      overview = []
      graph_data = []
      11.times { (overview << { :key => "acc_info", :value => "base" }) }
      101.times do
        (graph_data << { :name => "rooms", :data => ([10, 2]), :type => "line" })
      end
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => overview, :graph_data => graph_data })))
      assert_response(400)
      match_json([bad_request_error_pattern("overview", "It should only contain elements that have maximum of 10 account information"), bad_request_error_pattern("graph_data", "It should only contain elements that have maximum of 100 line items")])
    end
    it("create for mandatory additional fields") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ([{}]), :graph_data => ([{}]) })))
      assert_response(400)
      match_json([bad_request_error_pattern("overview", "key: This field cannot be empty; value: This field cannot be empty ({})"), bad_request_error_pattern("graph_data", "name: This field cannot be empty; data: This field cannot be empty; type: This field cannot be empty; type: Only line graph type is accepted ({})")])
    end
    it("create with invalid keys inside overview") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ([{ :invalid_field_1 => "sample_string" }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('overview', "overview: Unpermitted Params. Only key, value fields are permitted ({'invalid_field_1' => 'sample_string'})", code: :invalid_value)])
    end
    it("create with invalid keys inside graph data") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :color => "sample_string" }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('graph_data', "graph_data: Unpermitted Params. Only name, description, type, data, metric fields are permitted ({'color' => 'sample_string'})", code: :invalid_value)])
    end
    it("create with key in overview as null") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ([{ :key => nil, :value => "sample_value" }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('overview', "key: It should not be blank as this is a mandatory field ({'key' => nil, 'value' => 'sample_value'})", code: :invalid_value)])
    end
    it("create with key in overview as empty string") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ([{ :key => "", :value => "sample_value" }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('overview', "key: It should not be blank as this is a mandatory field ({'key' => '', 'value' => 'sample_value'})", code: :invalid_value)])
    end
    it("create with key in overview as string allowed limit exceeded") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ([{ :key => ("a" * 257), :value => "sample_value" }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('overview', "key: Has 257 characters, it should have minimum of 1 characters and can have maximum of 255 characters ({'key' => '#{("a" * 257)}', 'value' => 'sample_value'})", code: :invalid_value)])
    end
    it("create with value in overview as null") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ([{ :key => "sample_key", :value => nil }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('overview', "value: It should not be blank as this is a mandatory field ({'key' => 'sample_key', 'value' => nil})", code: :invalid_value)])
    end
    it("create with value in overview as empty string") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ([{ :key => "sample_key", :value => "" }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('overview', "value: It should not be blank as this is a mandatory field ({'key' => 'sample_key', 'value' => ''})", code: :invalid_value)])
    end
    it("create with value in overview as string allowed limit exceeded") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :overview => ([{ :key => "sample_key", :value => ("a" * 257) }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('overview', "value: Has 257 characters, it should have minimum of 1 characters and can have maximum of 255 characters ({'key' => 'sample_key', 'value' => '#{("a" * 257)}'})", code: :invalid_value)])
    end
    it("create with name in graph data as null") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => nil, :type => "line", :data => ([20, 10]) }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('graph_data', "name: It should not be blank as this is a mandatory field ({'name' => nil, 'type' => 'line', 'data' => [20, 10]})", code: :invalid_value)])
    end
    it("create with name in graph data as empty string") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "", :type => "line", :data => ([20, 10]) }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('graph_data', "name: It should not be blank as this is a mandatory field ({'name' => '', 'type' => 'line', 'data' => [20, 10]})", code: :invalid_value)])
    end
    it("create with name in graph data as string allowed limit exceeded") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => ("a" * 257), :type => "line", :data => ([20, 10]) }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('graph_data', "name: Has 257 characters, it should have minimum of 1 characters and can have maximum of 255 characters ({'name' => '#{("a" * 257)}', 'type' => 'line', 'data' => [20, 10]})", code: :invalid_value)])
    end
    it("create with description in graph data as null") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :description => nil, :type => "line", :data => ([20, 10]) }]) })))
      assert_response(201)
    end
    it("create with description in graph data as empty string") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :description => "", :type => "line", :data => ([20, 10]) }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('graph_data', "description: Has 0 characters, it should have minimum of 1 characters and can have maximum of 255 characters ({'name' => 'sample_name', 'description' => '', 'type' => 'line', 'data' => [20, 10]})", code: :invalid_value)])
    end
    it("create with description in graph data as string allowed limit exceeded") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :description => ("a" * 257), :type => "line", :data => ([20, 10]) }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('graph_data', "description: Has 257 characters, it should have minimum of 1 characters and can have maximum of 255 characters ({'name' => 'sample_name', 'description' => '#{("a" * 257)}', 'type' => 'line', 'data' => [20, 10]})", code: :invalid_value)])
    end
    it("create with metric in graph data as null") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :metric => nil, :type => "line", :data => ([20, 10]) }]) })))
      assert_response(201)
    end
    it("create with metric in graph data as empty string") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :metric => "", :type => "line", :data => ([20, 10]) }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('graph_data', "metric: Has 0 characters, it should have minimum of 1 characters and can have maximum of 255 characters ({'name' => 'sample_name', 'metric' => '', 'type' => 'line', 'data' => [20, 10]})", code: :invalid_value)])
    end
    it("create with metric in graph data as string allowed limit exceeded") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :metric => ("a" * 257), :type => "line", :data => ([20, 10]) }]) })))
      assert_response(400)
      match_json([bad_request_error_pattern('graph_data', "metric: Has 257 characters, it should have minimum of 1 characters and can have maximum of 255 characters ({'name' => 'sample_name', 'metric' => '#{("a" * 257)}', 'type' => 'line', 'data' => [20, 10]})", code: :invalid_value)])
    end
    it("create with type in graph data with random string") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :type => "square", :data => ([20, 10]) }]) })))
      assert_response(400)
      assert_includes(response.body, "type: Only line graph type is accepted")
    end
    it("create with data in graph data with non array") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :type => "line", :data => 10 }]) })))
      assert_response(400)
      assert_includes(response.body, "data: The value provided is of type Integer.It should be of type Array")
    end
    it("create with data in graph data contains non integer value") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :type => "line", :data => (["test", 10]) }]) })))
      assert_response(400)
      assert_includes(response.body, 'data: It should be of type Integer')
    end
    it("create with data in graph data contains negative integer value") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :type => "line", :data => ([-20, 10]) }]) })))
      assert_response(400)
      assert_includes(response.body, "data: should be an array of positive integer or -1 for unlimited")
    end
    it("create with data in graph with single non neg value") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :type => "line", :data => ([10]) }]) })))
      assert_response(400)
      assert_includes(response.body, "data: Second value is missing")
    end
    it("create with data in graph with unlimited second value") do
      post(:create, construct_params(:name => "tower", :application_type => "saas", :additional_data => ({ :graph_data => ([{ :name => "sample_name", :type => "line", :data => ([10, -1]) }]) })))
      assert_response(400)
      assert_includes(response.body, "data: Second value cannot be unlimited(-1) unless first value is unlimited(-1)")
    end
    it("create with additional fields") do
      begin
        @account.features.saas_app_management.create
        app_name = "tower"
        threshold = 40
        post(:create, construct_params(:name => app_name, :application_type => "saas", :insights_enabled => false, :minimum_usage_threshold => threshold, :additional_data => HashWithIndifferentAccess.new(:overview => ([{ :key => "acc_info", :value => "base" }]), :graph_data => ([{ :name => "rooms", :data => ([10, 2]), :type => "line" }]), :last_sync_date => Time.zone.now.iso8601)))
        assert_response(201)
        app = @account.cmdb_applications.find_by(:name => app_name)
        actual_response = parse_response(response.body)
        expected_response = app_show_pattern(app)
        expect(actual_response['application']['name']).to(eq(expected_response['application']['name']))
        expect(actual_response['application']['managed_by']).to(eq(expected_response['application']['managed_by']))
      ensure
        @account.features.saas_app_management.destroy
      end
    end
    it("create with saas fields without saas app feature") do
      @account.features.saas_app_management.destroy
      app_name = "tower"
      threshold = 40
      post(:create, construct_params(:name => app_name, :application_type => "saas", :insights_enabled => false, :minimum_usage_threshold => threshold, :additional_data => HashWithIndifferentAccess.new(:overview => ([{ :key => "acc_info", :value => "base" }]), :graph_data => ([{ :name => "rooms", :data => ([10, 2]), :type => "line" }]), :last_sync_date => Time.zone.now.iso8601)))
      assert_response(400)
      match_json([bad_request_error_pattern("insights_enabled", :invalid_field, :code => :invalid_field), bad_request_error_pattern("minimum_usage_threshold", :invalid_field, :code => :invalid_field)])
    end
    it("update with no fields") do
      app = create_application
      post(:update, construct_params(:id => app.id))
      assert_response(400)
      match_json(request_error_pattern(:missing_params))
    end
    it("update with invalid field in request") do
      app = create_application
      post(:update, construct_params(:id => app.id, :invalid_field => "invalid_value"))
      assert_response(400)
      match_json([bad_request_error_pattern("invalid_field", :invalid_field, :code => :invalid_field)])
    end
    it("update with non string name") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => 0))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("update with empty name") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => ""))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :too_long_too_short, :element_type => "characters", :current_count => 0, :min_count => 1, :max_count => (ApiConstants::MAX_LENGTH_STRING), :code => :invalid_value)])
    end
    it("update with duplicate name") do
      app = create_application
      post(:update, construct_params(:id => create_application.id, :name => app.name))
      assert_response(409)
      match_json([bad_request_error_pattern("name", :"It should be a unique value", :code => :duplicate_value)])
    end
    it("update with name exceeding char limit") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => ("a" * 257)))
      assert_response(400)
      match_json([bad_request_error_pattern("name", :too_long_too_short, :element_type => "characters", :current_count => 257, :min_count => 1, :max_count => (ApiConstants::MAX_LENGTH_STRING), :code => :invalid_value)])
    end
    it("update with non string app type") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :application_type => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("application_type", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("update with invalid app type") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :application_type => "sample"))
      assert_response(400)
      match_json([bad_request_error_pattern("application_type", :"It should be one of these values: 'desktop,saas,mobile'", :code => :invalid_value)])
    end
    it("update with invalid status") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :status => "sample"))
      assert_response(400)
      match_json([bad_request_error_pattern("status", :"It should be one of these values: 'restricted,ignored,managed,discovered,disabled,in review,needs review'", :code => :invalid_value)])
    end
    it("update with non string status") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :status => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("status", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("update other than mandatory status field holding null") do
      begin
        (test_app = create_application
        test_app.status = nil
        test_app.save(:validate => false)
        application_form = @account.cmdb_application_form
        status_field = application_form.default_fields.select { |x| (x.name == "status") }.first
        application_form.update_field(status_field.id, :required => true)
        put(:update, construct_params(:id => test_app.id, :publisher_id => nil))
        assert_response(200)
        expect(Cmdb::Application::STATUS_CODES.key(:discovered)).to(eq(test_app.reload.status_id)))
      ensure
        (test_app.destroy
        application_form.update_field(status_field.id, :required => false))
      end
    end
    it("update should not change status if no status param") do
      begin
        (managed_status_app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
        put(:update, construct_params(:id => managed_status_app.id, :name => ("#{managed_status_app.name}_#{Time.now.to_i}")))
        assert_response(200)
        managed_status_app.reload
        expect(managed_status_app.status_id).to_not(be_nil)
        expect(Cmdb::Application::STATUS_CODES.key(:managed)).to(eq(managed_status_app.status_id)))
      ensure
        managed_status_app.destroy
      end
    end
    it("update with non string description") do
      app = create_application
      post(:update, construct_params(:id => app.id, :description => 0))
      assert_response(400)
      match_json([bad_request_error_pattern("description", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("update with desc exceeding char limit") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :description => ("a" * 2001)))
      assert_response(400)
      match_json([bad_request_error_pattern("description", :"Has 2001 characters, it can have maximum of 2000 characters")])
    end
    it("update with non string notes") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :notes => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("notes", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("update with notes exceeding char limit") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :notes => ("a" * 2001)))
      assert_response(400)
      match_json([bad_request_error_pattern("notes", :"Has 2001 characters, it can have maximum of 2000 characters")])
    end
    it("update with invalid publisher id") do
      app = create_application
      invalid_id = (@account.itil_vendors.last.id + 1000)
      post(:update, construct_params(:id => app.id, :name => "chrome", :publisher_id => invalid_id))
      assert_response(400)
      match_json([bad_request_error_pattern("publisher_id", invalid_id, :code => :invalid_value, :prepend_msg => "There is no publisher who corresponds to this ID: ")])
    end
    it("update with non integer publisher id") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :publisher_id => "1"))
      assert_response(400)
      match_json([bad_request_error_pattern("publisher_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :prepend_msg => :input_received, :given_data_type => (String))])
    end
    it("update with negative publisher id") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :publisher_id => -1))
      assert_response(400)
      match_json([bad_request_error_pattern("publisher_id", :"It should be of type Positive Integer", :code => :invalid_value)])
    end
    it("update with invalid managed by id") do
      app = create_application
      invalid_id = (@account.users.last.id + Time.now.to_i)
      post(:update, construct_params(:id => app.id, :name => "chrome", :managed_by_id => invalid_id))
      assert_response(400)
      match_json([bad_request_error_pattern("managed_by_id", invalid_id, :code => :invalid_value, :prepend_msg => "There is no user who corresponds to this ID: ")])
    end
    it("update with non integer managed by id") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :managed_by_id => "1"))
      assert_response(400)
      match_json([bad_request_error_pattern("managed_by_id", :datatype_mismatch, :expected_data_type => "Positive Integer", :prepend_msg => :input_received, :given_data_type => (String))])
    end
    it("update with negative managed by id") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :managed_by_id => -1))
      assert_response(400)
      match_json([bad_request_error_pattern("managed_by_id", :"It should be of type Positive Integer", :code => :invalid_value)])
    end
    it("update with non string category") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :category => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("category", :datatype_mismatch, :expected_data_type => (String), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("update with category exceeding char limit") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :category => ("a" * 257)))
      assert_response(400)
      match_json([bad_request_error_pattern("category", :"Has 257 characters, it can have maximum of 255 characters", :code => :invalid_value)])
    end
    it("update with non array sources") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :sources => 1))
      assert_response(400)
      match_json([bad_request_error_pattern("sources", :datatype_mismatch, :expected_data_type => (Array), :prepend_msg => :input_received, :given_data_type => (Integer), :code => :datatype_mismatch)])
    end
    it("update with more than 10 sources") do
      app = create_application
      app_name = ("app" + Time.now.to_i.to_s)
      sources = []
      11.times { |i| (sources << "source_#{i}") }
      post(:update, construct_params(:id => app.id, :name => app_name, :sources => sources))
      assert_response(400)
      match_json([bad_request_error_pattern("sources", :"Sources can have maximum of 10 values", :code => :invalid_value)])
    end
    it("update with array of non string values as sources") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :sources => ([1])))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('sources', '[0]', :'It should be of type String', code: :datatype_mismatch)])
    end
    it("update with array of string exceeding char limit in sources") do
      app = create_application
      post(:update, construct_params(:id => app.id, :name => "chrome", :sources => ([("a" * 51)])))
      assert_response(400)
      match_json([bad_request_error_pattern_with_nested_field('sources', '[0]', :too_long_too_short, element_type: 'characters', current_count: 51, min_count: 1, max_count: 50, code: :invalid_value)])
    end
    it("update sources with same sources in differentcase") do
      app = create_application
      sources = [("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]
      app.sources = [create_app_source(sources.first.upcase)]
      app.sources = [create_app_source(sources.second.capitalize)]
      update_params = { :sources => sources }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      app.reload
      expect(app.sources.size).to(eq(1))
      expect(app.sources.first.name).to(eq(sources.first.upcase))
    end
    it("update application sources with different sources list") do
      app = create_application
      app.sources = [create_app_source]
      sources = [("desktop_" + Time.now.to_i.to_s), ("SAAS_" + Time.now.to_i.to_s)]
      update_params = { :sources => sources }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      app.reload
      expect(app.sources.size).to(eq(1))
      assert_includes(sources, app.sources.first.name)
    end
    it("update without manage ci privilege") do
      begin
        app = create_application
        allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
        post(:update, construct_params(:id => app.id, :name => "chrome"))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      ensure

      end
    end
    it("update without cmdb featue") do
      begin
        (@account.features.cmdb.destroy
        @account.reload
        app = create_application
        post(:update, construct_params(:id => app.id, :name => "chrome"))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        @account.features.cmdb.create
      end
    end
    it("update with invalid id") do
      post(:update, construct_params(:id => 999999))
      assert_response(404)
    end
    it("update") do
      app = create_application
      sources = [("desktop_" + Time.now.to_i.to_s), ("saas_" + Time.now.to_i.to_s)]
      update_params = { :name => Faker::Lorem.words(number: 3).join(""), :description => Faker::Lorem.words(number: 10).join(""), :category => ("cat" + Time.now.to_i.to_s), :notes => Faker::Lorem.words(number: 10).join(""), :status => "managed", :application_type => "saas", :sources => sources, :publisher_id => @account.itil_vendors.first.id, :managed_by_id => @account.users.first.id }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      app.reload
      expect(app.name).to(eq(update_params[:name]))
      expect(app.description).to(eq(update_params[:description]))
      expect(app.notes).to(eq(update_params[:notes]))
      expect(app.application_category.name).to(eq(update_params[:category]))
      expect(Cmdb::Application::STATUS_CODES[app.status_id].to_s).to(eq(update_params[:status]))
      expect(Cmdb::Application::APP_TYPES[app.application_type].to_s).to(eq(update_params[:application_type]))
      expect(app.source_names).to(eq([update_params[:sources].first]))
      expect(app.manufacturer.id).to(eq(update_params[:publisher_id]))
      expect(app.user_id).to(eq(update_params[:managed_by_id]))
    end
    it("update with possible nil values") do
      app = create_application
      app.sources = [create_app_source]
      update_params = { :description => nil, :category => nil, :notes => nil, :status => nil, :publisher_id => nil, :managed_by_id => nil, :sources => ([]) }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      app.reload
      expect(app.description).to(be_nil)
      expect(app.notes).to(be_nil)
      expect(app.category_id).to(be_nil)
      expect(Cmdb::Application::STATUS_CODES.key(:discovered)).to(eq(app.status_id))
      expect(app.manufacturer_id).to(be_nil)
      expect(app.user_id).to(be_nil)
      expect(app.sources).to(eq([]))
    end
    it("update with single source for application which already has sources") do
      app = create_application
      app.sources = [create_app_source]
      update_params = { :source => ("Desktop_" + Time.now.to_i.to_s) }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      app.reload
      expect(app.sources.size).to(eq(1))
    end
    it("update with single source for application which already has the same source") do
      app = create_application
      app.sources = [create_app_source]
      source_name = app.sources.first.name
      update_params = { :source => source_name }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      app.reload
      expect(app.sources.size).to(eq(1))
      expect(app.sources.first.name).to(eq(source_name))
    end
    it("update with single source for application which already has the same source in different case") do
      app = create_application
      app.sources = [create_app_source]
      source_name = app.sources.first.name
      update_params = { :source => source_name.capitalize }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      app.reload
      expect(app.sources.size).to(eq(1))
      expect(app.sources.first.name).to(eq(source_name))
    end
    it("update with null additional fields") do
      app = create_application
      update_params = { :additional_data => nil }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(400)
      match_json([bad_request_error_pattern("additional_data", "The value provided is of type Null.It should be of type key/value pair", :code => :data_type_mismatch)])
    end
    it("update with empty hash for additional data") do
      app = create_application(:additional_data => HashWithIndifferentAccess.new(:overview => ([{ :key => "acc_info", :value => "base" }]), :graph_data => ([{ :name => "rooms", :data => ([10, 2]), :type => "line" }])))
      update_params = { :notes => "notes", :description => "desc", :additional_data => ({}) }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_show_pattern(app.reload)
      expect(expected_response).to(eq(actual_response))
      expect(actual_response["application"]["additional_data"]["last_sync_date"]).to(be_nil)
    end
    it("update with modified additional fields") do
      app = create_application(:additional_data => HashWithIndifferentAccess.new(:overview => ([{ :key => "acc_info", :value => "base" }]), :graph_data => ([{ :name => "rooms", :data => ([10, 2]), :type => "line" }])))
      update_params = { :additional_data => HashWithIndifferentAccess.new(:overview => ([{ :key => "acc_name", :value => "test" }]), :graph_data => ([{ :name => "chat", :data => ([100, 20]), :type => "line" }])) }
      post(:update, construct_params({ :id => app.id }, update_params))
      assert_response(200)
      actual_response = parse_response(response.body)
      app.reload
      expected_response = app_show_pattern(app)
      expect(actual_response['application']['name']).to(eq(expected_response['application']['name']))
      expect(actual_response['application']['managed_by']).to(eq(expected_response['application']['managed_by']))
    end
    it("destroy") do
      app = create_application
      delete(:destroy, controller_params(:id => app.id))
      assert_response(204)
      expect(Cmdb::Application.find_by(:name => app.name)).to(be_nil)
    end
    it("destroy with invalid id") do
      delete(:destroy, construct_params(:id => 2000))
      assert_response(404)
    end
    it("destroy without privilege") do
      begin
        app = create_application
        allow_any_instance_of(ApiApplicationController).to(receive(:api_current_user).and_return(@user))
        delete(:destroy, construct_params(:id => app.id))
        assert_response(403)
        match_json(request_error_pattern(:access_denied))
      ensure

        expect(Cmdb::Application.find_by(:name => app.name)).to_not(be_nil)
      end
    end
    it("destroy with contracts associated") do
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      construct_licenses(app.id, 1)
      delete(:destroy, controller_params(:id => app.id))
      assert_response(400)
      match_json([bad_request_error_pattern("base", "Cannot delete software when Contracts are associated")])
      expect(Cmdb::Application.find_by(:name => app.name)).to_not(be_nil)
    end
    it("destroy with installations") do
      app = create_application
      3.times { create_installation(:application => app) }
      Sidekiq::Testing.inline! do
        delete(:destroy, controller_params(:id => app.id))
      end
      assert_response(204)
      expect(Cmdb::Application.find_by(:name => app.name)).to(be_nil)
      expect(Cmdb::ApplicationInstallation.where(:application_id => app.id)).to(be_empty)
    end
    it("destroy with catalog items") do
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      sw_catalog_item_id = create_service_item(create_service_category.id, :product_id => app.id, :item_type => Catalog::ItemConstants::ITEM_TYPE[:software]).id
      Sidekiq::Testing.inline! do
        delete(:destroy, controller_params(:id => app.id))
      end
      assert_response(204)
      expect(Cmdb::Application.find_by(:name => app.name)).to(be_nil)
      expect(Catalog::Item.find(sw_catalog_item_id).product_id).to(be_nil)
    end
    it("destroy with app users") do
      app = create_application
      create_app_user(:application => app)
      Sidekiq::Testing.inline! do
        delete(:destroy, controller_params(:id => app.id))
      end
      assert_response(204)
      expect(Cmdb::Application.find_by(:name => app.name)).to(be_nil)
      expect(Cmdb::ApplicationUser.where(:application_id => app.id)).to(be_empty)
    end
    it("bulk destroy for single app") do
      app = create_application
      delete(:bulk_destroy, controller_params(:ids => app.id.to_s))
      assert_response(204)
      expect(Cmdb::Application.find_by(:name => app.name)).to(be_nil)
    end
    it("bulk destroy for multiple apps") do
      apps = []
      3.times { (apps << create_application) }
      delete(:bulk_destroy, controller_params(:ids => apps.map(&:id).join(",")))
      assert_response(204)
      expect(Cmdb::Application.where(:name => apps.map(&:name))).to(be_empty)
    end
    it("bulk destroy without ids") do
      delete(:bulk_destroy, controller_params)
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :missing_field)])
    end
    it("bulk destroy with ids empty") do
      delete(:bulk_destroy, controller_params(:ids => ""))
      assert_response(400)
      match_json([bad_request_error_pattern("ids", :missing_field)])
    end
    it("bulk destroy without privilege") do
      begin
        (app = create_application
        allow_any_instance_of(User).to(receive(:privilege?).with(:delete_ci, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false))
        delete(:bulk_destroy, controller_params(:ids => app.id.to_s))
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

        expect(Cmdb::Application.find_by(:name => app.name)).to_not(be_nil)
      end
    end
    it("bulk destroy with installations") do
      apps = []
      3.times do
        app = create_application
        create_installation(:application => app)
        (apps << app)
      end
      delete(:bulk_destroy, controller_params(:ids => apps.map(&:id).join(",")))
      assert_response(204)
      expect(Cmdb::Application.where(:name => apps.map(&:name))).to(be_empty)
    end
    it("bulk destroy with contracts associated") do
      apps = []
      3.times do
        app = create_application
        construct_licenses(app.id, 1)
        (apps << app)
      end
      delete(:bulk_destroy, controller_params(:ids => apps.map(&:id).join(",")))
      assert_response(400)
      expect(Cmdb::Application.where(:name => apps.map(&:name)).size).to(eq(3))
      actual_response = parse_response(response.body)
      expected_response = []
      apps.each do |app|
        errors = [{ :id => app.id, :http_code => 400, :code => "invalid_value", :field => "base", :message => "Cannot delete software when Contracts are associated" }]
        expected_response = expected_response.concat(construct_bulk_errors(errors))
      end
      expected_response.each do |exp_response|
        assert_includes(actual_response, exp_response)
      end
    end
    it("bulk destroy with invalid user id") do
      app = create_application
      invalid_ids = [55555, 44444]
      delete(:bulk_destroy, controller_params(:ids => invalid_ids.join(",")))
      assert_response(404)
      actual_response = parse_response(response.body)
      expected_response = []
      invalid_ids.each do |invalid_id|
        errors = [{ :id => invalid_id, :http_code => 404, :code => "invalid_id", :field => "ids", :message => ("There is no record matching the id: #{invalid_id}") }]
        expected_response = expected_response.concat(construct_bulk_errors(errors))
      end
      expect(actual_response).to(eq(expected_response))
    end
    it("bulk destroy with two response multi status partial success") do
      apps = []
      2.times { (apps << create_application) }
      app_with_contract = create_application
      construct_licenses(app_with_contract.id, 1)
      id_array = apps.map(&:id)
      delete(:bulk_destroy, controller_params(:ids => id_array.push(app_with_contract.id).join(",")))
      assert_response(207)
      actual_response = parse_response(response.body)
      expected_response = bulk_delete_pattern(apps.map(&:id))
      errors = [{ :id => app_with_contract.id, :http_code => 400, :code => "invalid_value", :field => "base", :message => "Cannot delete software when Contracts are associated" }]
      expected_response = expected_response.concat(construct_bulk_errors(errors))
      expected_response.each do |exp_response|
        assert_includes(actual_response, exp_response)
      end
    end
    it("bulk destroy with two response multi status both failures") do
      app_with_contract = create_application
      construct_licenses(app_with_contract.id, 1)
      invalid_id = 12345
      id_array = []
      delete(:bulk_destroy, controller_params(:ids => id_array.push([invalid_id, app_with_contract.id]).join(",")))
      assert_response(207)
      actual_response = parse_response(response.body)
      errors = [{ :id => invalid_id, :http_code => 404, :code => "invalid_id", :field => "ids", :message => ("There is no record matching the id: #{invalid_id}") }, { :id => app_with_contract.id, :http_code => 400, :code => "invalid_value", :field => "base", :message => "Cannot delete software when Contracts are associated" }]
      expected_response = construct_bulk_errors(errors)
      expect(actual_response).to(eq(expected_response))
    end
    it("bulk destroy with three response multi status") do
      apps = []
      2.times { (apps << create_application) }
      app_with_contract = create_application
      construct_licenses(app_with_contract.id, 1)
      invalid_id = 12345
      id_array = apps.map(&:id)
      delete(:bulk_destroy, controller_params(:ids => id_array.push([invalid_id, app_with_contract.id]).join(",")))
      assert_response(207)
      actual_response = parse_response(response.body)
      expected_response = bulk_delete_pattern(apps.map(&:id))
      errors = [{ :id => invalid_id, :http_code => 404, :code => "invalid_id", :field => "ids", :message => ("There is no record matching the id: #{invalid_id}") }, { :id => app_with_contract.id, :http_code => 400, :code => "invalid_value", :field => "base", :message => "Cannot delete software when Contracts are associated" }]
      expected_response = expected_response.concat(construct_bulk_errors(errors))
      expected_response.each do |exp_response|
        assert_includes(actual_response, exp_response)
      end
    end
    it("bulk to ensure associations destroy") do
      app = create_application(:name => "test_delete_app")
      app_installation = create_installation(:application => app)
      app.sources = [create_app_source]
      app_source = app.sources.first
      app_user = create_app_user(:application => app)
      app_user_source = add_source_to_app_user(:app_user => app_user)
      Sidekiq::Testing.inline! do
        delete(:bulk_destroy, controller_params(:ids => app.id.to_s))
        expect(Cmdb::Application.find_by(:id => app.id)).to(be_nil)
        expect(Cmdb::ApplicationUser.find_by(:id => app_user.id)).to(be_nil)
        expect(Cmdb::ApplicationInstallation.find_by(:id => app_installation.id)).to(be_nil)
        expect(Cmdb::SourceMapping.where(:item_type => 1, :item_id => app.id)).to(be_empty)
        expect(Cmdb::SourceMapping.where(:item_type => 2, :item_id => app_user.id)).to(be_empty)
      end
    end
    it("status update po item change") do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
      @account.add_features(["purchase_order"])
      app = create_application(:name => "test app", :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      po = create_po(app)
      expect(po.items.first.item_type_id).to(eq(2))
      app.update_attribute(:status_id, Cmdb::Application::STATUS_CODES.key(:restricted))
      po.reload
      expect(po.items.first.item_type_id).to(eq(3))
      @account.remove_features(["purchase_order"])
    ensure
      po_form.destroy!
    end
    it("destroy update po item changs") do
      po_form = @account.build_purchase_order_form(name: 'Purchase Order Form'.freeze, fields: [])
      po_form.save!
      @account.add_features(["purchase_order"])
      app = create_application(:name => "test app", :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      po = create_po(app)
      expect(po.items.first.item_type_id).to(eq(2))
      app.destroy
      po.reload
      expect(po.items.first.item_type_id).to(eq(3))
      @account.remove_features(["purchase_order"])
    ensure
      po_form.destroy!
    end
    it("summary for invalid software id") do
      get(:summary, controller_params(:id => 0))
      assert_response(404)
      expect(response.body).to(eq(""))
    end
    it("summary for non managed software") do
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:ignored), :application_type => Cmdb::Application::APP_TYPES.key(:saas))
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response.keys.size).to(eq(1))
      expect(actual_response.keys.first).to(eq("usage_overview"))
    end
    it("summary for non managed non saas software") do
      app = create_application(:status_id => Cmdb::Application::STATUS_CODES.key(:ignored), :application_type => Cmdb::Application::APP_TYPES.key(:desktop))
      get(:summary, controller_params(:id => app.id))
      actual_response = parse_response(response.body)
      assert_response(200)
      expect(actual_response.empty?).to(eq(true))
    end
    it("summary without cmdb feature") do
      begin
        (@account.features.cmdb.destroy
        @account.reload
        get(:summary, controller_params(:id => 0))
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        @account.features.cmdb.create
      end
    end
    it("summary without contract feature") do
      begin
        (@account.features.contract.destroy
        @account.reload
        app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:saas), :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
        get(:summary, controller_params(:id => app.id))
        assert_response(200)
        actual_response = parse_response(response.body)
        expected_response = app_summary_pattern(app)
        expect(actual_response).to(eq(expected_response)))
      ensure
        @account.features.contract.create
      end
    end
    it("summary for sw with no contract and no user") do
      app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:saas), :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_summary_pattern(app)
      expect(actual_response).to(eq(expected_response))
    end
    it("summary for sw having contract in diff status other than active") do
      Cmdb::Contract.destroy_all
      app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:saas), :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      @contract = create_license(name: 'Contract_1', contract_id: 'CNTR_1', contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: app.id, current_data_attributes: ({ status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:draft], start_date: ("#{Time.zone.today.years_ago(1).strftime("%Y/%m/%d")}"), end_date: ("#{Date.tomorrow.strftime("%Y/%m/%d")}"), cost: 100, renewal_items_attributes: ([{ name: 'item_1', item_count: 1, cost: 10 }]) }))
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expected_response = app_summary_pattern(app)
      expect(actual_response).to(eq(expected_response))
    end
    it("summary fields") do
      app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:saas), :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      licenses = []
      2.times do |i|
        con = create_license(:name => ("Contract_#{i}"), :contract_id => ("CNTR_#{i}"), :contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], :start_date => ("#{Date.today.years_ago(1).strftime("%Y/%m/%d")}"), :end_date => ("#{Date.tomorrow.strftime("%Y/%m/%d")}"), :cost => ((100 + i) + 1), :renewal_items_attributes => ([{ :name => ("item_#{(i + 1)}"), :item_count => (i + 1), :cost => 10 }, { :name => ("item_#{(i + 10)}"), :item_count => ((i + 1) * 10), :cost => 10 }]) }))
        con.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        (licenses << con)
      end
      create_app_user(:application => app, :contract_id => licenses[0].id, :first_used => Date.today, :last_used => Date.today)
      create_app_user(:application => app, :contract_id => licenses[1].id, :first_used => Date.today.months_ago(3), :last_used => Date.today.months_ago(3))
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect("active" => 0, "low_usage" => 0, "no_usage" => 2, "no_usage_data" => 0).to(eq(actual_response["usage_overview"]))
      expect("licenses_purchased" => 3, "user_count" => 2, "installation_count" => 0).to(eq(actual_response["utilization_overview"]))
      expect("total_contract_value" => "203.0", "exp_or_renewal_type" => "expiry", "exp_or_renewal_date" => licenses[0].end_date.to_time.utc.iso8601).to(eq(actual_response["license_overview"]))
    end
    it("summary for sw with unlimited count") do
      app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:saas), :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      licenses = []
      2.times do |i|
        con = create_license(:name => ("Contract_#{i}"), :contract_id => ("CNTR_#{i}"), :contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], :start_date => ("#{Date.today.years_ago(1).strftime("%Y/%m/%d")}"), :end_date => ("#{Date.tomorrow.strftime("%Y/%m/%d")}"), :cost => ((100 + i) + 1), :renewal_items_attributes => ([{ :name => ("item_#{(i + 1)}"), :cost => 10 }]) }))
        con.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
        (licenses << con)
      end
      create_app_user(:application => app, :contract_id => licenses[0].id, :first_used => Date.today, :last_used => Date.today)
      create_app_user(:application => app, :contract_id => licenses[1].id, :first_used => Date.today.months_ago(3), :last_used => Date.today.months_ago(3))
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect("licenses_purchased" => "unlimited", "user_count" => 2, "installation_count" => 0).to(eq(actual_response["utilization_overview"]))
    end
    it("summary for sw with non expiring contract") do
      Cmdb::Contract.destroy_all
      app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:saas), :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      contract = create_license( name: 'Contract_1', contract_id: 'CNTR_1', contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], application_id: app.id, current_data_attributes: ({ status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], renewal_items_attributes: ([{ cost: 10, name: 'item_1' }]) }))
      renewal = contract.renewals.first
      renewal.start_date = nil
      renewal.end_date = nil
      renewal.save(validate: false)
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = JSON.parse(response.body)
      expect(["total_contract_value"]).to(eq(actual_response["license_overview"].keys))
    end
    it("summary for sw with renewals") do
      app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:saas), :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      @contract = create_license(
        name: 'Contract_1',
        contract_id: 'CNTR_1',
        contract_type: Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software],
        application_id: app.id,
        current_data_attributes: {
          status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active],
          start_date: Date.yesterday.years_ago(1).strftime('%Y/%m/%d'),
          end_date: Time.zone.today.strftime('%Y/%m/%d'),
          cost: 100,
          renewal_items_attributes: [{ name: 'item_1', item_count: 1, cost: 10 }]
        }
      )

      @contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])

      create_renewal(
        contract_id: @contract.id,
        status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved],
        history_type: ::Contract::ContractsTestHelper::HISTORY_KEYS_BY_TOKEN[:future],
        renewal_type: Contract::ContractsTestHelper::RENEWAL_TYPE_OPTIONS.key('cmdb.contract.renewal'),
        cost: 1500,
        start_date: (Time.zone.today + 2.days).strftime('%Y/%m/%d'),
        end_date: (Time.zone.today + 12.days).strftime('%Y/%m/%d')
      )

      @contract.renewal.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved])
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect("total_contract_value" => "100.0", "exp_or_renewal_type" => "renewal", "exp_or_renewal_date" => @contract.renewal.start_date.to_time.utc.iso8601).to(eq(actual_response["license_overview"]))
    end
    it("summary for sw with extension") do
      app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:saas), :status_id => Cmdb::Application::STATUS_CODES.key(:managed))
      @contract = create_license(:name => "Contract_1", :contract_id => "CNTR_1", :contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], :start_date => ("#{Date.today.years_ago(1).strftime("%Y/%m/%d")}"), :end_date => ("#{Date.tomorrow.strftime("%Y/%m/%d")}"), :cost => 100, :renewal_items_attributes => ([{ :name => "item_1", :item_count => 1, :cost => 10 }]) }))
      @contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      create_renewal(contract_id: @contract.id, status: Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved], history_type: ::Contract::ContractsTestHelper::HISTORY_KEYS_BY_TOKEN[:future], renewal_type: Contract::ContractsTestHelper::RENEWAL_TYPE_OPTIONS.key('cmdb.contract.extension'), cost: rand(1000..3000), start_date: Date.tomorrow.strftime('%Y/%m/%d'), end_date: (Date.tomorrow + 10.days).strftime('%Y/%m/%d'))
      @contract.renewal.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:approved])
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect("total_contract_value" => "100.0", "exp_or_renewal_type" => "expiry", "exp_or_renewal_date" => @contract.renewal.end_date.to_time.utc.iso8601).to(eq(actual_response["license_overview"]))
    end
    it("summary for non saas software") do
      app = create_application(:application_type => Cmdb::Application::APP_TYPES.key(:desktop))
      @contract = create_license(:name => "Contract_1", :contract_id => "CNTR_1", :contract_type => Contract::ContractConstants::TYPE_KEYS_BY_TOKEN[:software], :application_id => app.id, :current_data_attributes => ({ :status => Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active], :start_date => ("#{Date.today.years_ago(1).strftime("%Y/%m/%d")}"), :end_date => ("#{Date.tomorrow.strftime("%Y/%m/%d")}"), :cost => 100, :renewal_items_attributes => ([{ :name => "item_1", :item_count => 1, :cost => 10 }]) }))
      @contract.current_data.process_approval(Contract::ContractConstants::STATUS_KEYS_BY_TOKEN[:active])
      create_app_user(:application => app)
      get(:summary, controller_params(:id => app.id))
      assert_response(200)
      actual_response = parse_response(response.body)
      expect(actual_response["usage_overview"]).to(be_nil)
      expect("total_contract_value" => "100.0", "exp_or_renewal_type" => "expiry", "exp_or_renewal_date" => @contract.end_date.to_time.utc.iso8601).to(eq(actual_response["license_overview"]))
      expect("licenses_purchased" => 1, "user_count" => 1, "installation_count" => 0).to(eq(actual_response["utilization_overview"]))
    end
    it("redis cleanup on saas app management feature destroy") do
      set_others_hash_key(Redis::RedisKeys.key(:saas_cost_insights, @account.id), "dummy_key", "dummy_value")
      feature_enabled = false
      if @account.features.saas_app_management? then
        feature_enabled = true
        @account.features.saas_app_management.destroy
      end
      BaseRedis.set_others_sorted_key(Itil::RedisKeys.const_get("SAAS_APP_MANAGEMENT_DATA_DROP"), Date.today.to_time.to_i, @account.id)
      Sidekiq::Testing.inline! do
        GlobalSidekiqWorker.enqueue(DestroyFeatureData, {})
        expect({}).to(eq(get_others_hash_keys(Redis::RedisKeys.key(:saas_cost_insights, @account.id))))
      end
      @account.features.saas_app_management.create if feature_enabled
    end
    it("redis cleanup on saas app management trial feature destroy") do
      set_others_hash_key(Redis::RedisKeys.key(:saas_cost_insights, @account.id), "dummy_key", "dummy_value")
      feature_enabled = false
      if @account.features.saas_app_management_trial? then
        feature_enabled = true
        @account.features.saas_app_management_trial.destroy
      end
      BaseRedis.set_others_sorted_key(Itil::RedisKeys.const_get("SAAS_APP_MANAGEMENT_TRIAL_DATA_DROP"), Date.today.to_time.to_i, @account.id)
      Sidekiq::Testing.inline! do
        GlobalSidekiqWorker.enqueue(DestroyFeatureData, {})
        expect({}).to(eq(get_others_hash_keys(Redis::RedisKeys.key(:saas_cost_insights, @account.id))))
      end
      @account.features.saas_app_management_trial.create if feature_enabled
    end
    it("check saas feature without cmdb") do
      begin
        (@account.features.cmdb.destroy
        @account.reload
        get(:check_saas_feature, controller_params)
        assert_response(403)
        match_json(request_error_pattern(:require_feature, :feature => "Cmdb")))
      ensure
        @account.features.cmdb.create
      end
    end
    it("check saas feature without saas enabled") do
      @account.features.saas_app_management.destroy
      get(:check_saas_feature, controller_params)
      assert_response(200)
      match_json(:saas_app_management => false, :pod => PodConfig["CURRENT_POD"])
    end
    it("check saas feature with saas enabled") do
      @account.features.saas_app_management.create
      get(:check_saas_feature, controller_params)
      assert_response(200)
      match_json(:saas_app_management => true, :pod => PodConfig["CURRENT_POD"])
    end
    it("check saas feature without admin privilege") do
      begin
        (allow_any_instance_of(User).to(receive(:privilege?).with(:admin_tasks, nil, options: { workspace_id: nil, account_level_access: false }).and_return(false))
        get(:check_saas_feature, controller_params)
        assert_response(403)
        match_json(request_error_pattern(:access_denied)))
      ensure

      end
    end
    it('bulk update for for saas ignored software with allow status change as false') do
      apps = []
      2.times do
        app = create_application(status_id: Cmdb::Application::STATUS_CODES.key(:ignored), application_type: Cmdb::Application::APP_TYPES.key(:saas))
        app.allow_status_change = false
        app.save(validate: false)
        apps << app
      end
      ids = apps.map(&:id)
      params_hash = { ids: ids, status_id: Cmdb::Application::STATUS_CODES.key(:managed) }
      put(:update, construct_params({ id: 'bulk' }, params_hash))
      actual_response = parse_response(response.body)
      actual_response['applications']['failed'] = actual_response['applications']['failed'].sort_by { |h| h['id'] } # Sort 'failed' array in ascending order based on 'id'
      failed_array = ids.map { |restricted_app_id| construct_ignore_status_change_restricted_app_hash(restricted_app_id) }.sort_by { |h| h['id'] }
      app_hash = { 'succeeded' => ([]), 'failed' => failed_array }
      expected_response = app_bulk_update_pattern(app_hash, {error_id:'application_ignore_status_change_restricted'})
      puts "expected_response => #{expected_response}"
      puts "actual_response => #{actual_response}"
      expect(actual_response).to(eq(expected_response))
    end
    it('status update for saas ignored software with allow status change as false') do
      app = create_application(status_id: Cmdb::Application::STATUS_CODES.key(:ignored), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      app.allow_status_change = false
      app.save(validate: false)
      update_params = { status: 'managed' }
      post(:update, construct_params({ id: app.id }, update_params))
      assert_response(400)
      match_json([bad_request_error_pattern('status_id', :application_ignore_status_change_restricted, code: 'application_ignore_status_change_restricted')])
    end
    it('model update for saas ignored software with allow status change as false') do
      app = create_application(status_id: Cmdb::Application::STATUS_CODES.key(:ignored), application_type: Cmdb::Application::APP_TYPES.key(:saas))
      app.allow_status_change = false
      app.save(validate: false)

      app.status_id = Cmdb::Application::STATUS_CODES.key(:managed)
      app.save(validate: true)
      expect(app.errors.first.options[:code]).to(eq(:application_ignore_status_change_restricted))
      expect(Cmdb::Application.find_by(id: app.id).status_id).to(eq(Cmdb::Application::STATUS_CODES.key(:ignored)))
    end
    def create_po(app)
      vendor = Itil::Vendor.first
      po = Pom::PurchaseOrder.new(:name => "po_name", :po_number => "PO-1234", :vendor_id => vendor.id, :vendor_details => "vendor details", :shipping_address => "abc", :billing_same_as_shipping => true, :currency_code => "USD", :account_id => @account.id, :status_id => 20, :items_attributes => ([{ :name => app.name, :item_type_id => 2, :item_id => app.id, :description => app.name, :cost => 77.3, :ordered => 2, :tax => 10.5 }]))
      po.user_id = 1
      po.save!
      po
    end
  end
end
