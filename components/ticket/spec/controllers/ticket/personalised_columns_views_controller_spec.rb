require_relative '../../spec_helper'

module Ticket
  RSpec.describe PersonalisedColumnsViewsController, type: :controller, v2_controller: true do
    routes { Ticket::Engine.routes }
    include(::Ticket::TicketFieldsTestHelper)
    include(::Redis::TicketsRedis)
    include(::Ticket::PersonalisedViewHelper)
    include ::WorkspaceHelper

    before do
      setup
      key = (Itil::RedisKeys::URGENCY_IMPACT_KEY % { :account_id => @account.id })
      set_tickets_redis_key(key, true, false)
      unless @account.features_included?(:default_category) then
        @account.features.default_category.create
      end
    end
    it("ticket personalised columns views") do
      params = get_params
      post(:save, construct_params(params))
      assert_response(200)
      expect(controller.send("load_personalised_columns").data_set.deep_symbolize_keys).to(eq(params))
    end
    it("ticket personalised columns views when field count greater than 20") do
      params = get_params
      params[:columns].merge!((8..22).each_with_object({}) { |i, h| h["key#{i}"] = (3 + i) })
      post(:save, construct_params(params))
      assert_response(400)
    end
    it("ticket personalised columns views with invalid column") do
      post(:save, construct_params(:columns => ({ :requester => 1, :ticket_subject => 2, :test_field => 3 })))
      assert_response(400)
    end
    it("ticket personalised columns views with custom paragraph should throw error") do
      custom_field = create_custom_field("test_custom_paragraph", "paragraph")
      post(:save, construct_params(:columns => ({ :requester => 1, :"#{custom_field.name}" => 2 })))
      assert_response(400)
    end
    it("ticket personalised columns views when column value is not integer") do
      post(:save, construct_params(:columns => ({ :requester => 1, :display_id => "2" })))
      assert_response(400)
    end
    it("ticket personalised columns views when column value is negative integer") do
      post(:save, construct_params(:columns => ({ :requester => 1, :display_id => -2 })))
      assert_response(400)
    end
    it("ticket personalised columns views when column value is negative integer") do
      post(:save, construct_params(:columns => ({ :requester => 1, :display_id => -2 })))
      assert_response(400)
    end
    it("ticket personalised columns views when empty columns hash sent") do
      post(:save, construct_params(:columns => ({})))
      assert_response(400)
    end
    it("ticket personalised columns views when mandatory columns not present") do
      post(:save, construct_params(:columns => ({ :requester => 1 })))
      assert_response(400)
    end
    it("ticket personalised columns views when mandatory columns not present for ember") do
      post(:save, construct_params({ columns: { requester: 1 }}))
      assert_response(400)
    end
    it("save frozen columns") do
      patch(:save_frozen_columns, construct_params(columns: {}, frozen_columns: ['ticket_subject'], type: 'TICKET', version: 'private'))
      assert_response(200)
    end
    it("save for custom fields") do
      custom_field = create_custom_field("custom_field_219030921", "number")
      field_name = "cf_#{custom_field.field_display_name}"
      post(:save, construct_params(:columns => ({ :requester => 1, :display_id => 2, :"#{field_name}" => 3, :ticket_subject => 4 })))
      assert_response(200)
      custom_field.destroy
    end
    it("save for custom nested fields") do
      custom_field = create_dependent_custom_field(["test_custom_country", "test_custom_state", "test_custom_city"])
      field_name = "cf_#{custom_field.field_display_name}"
      nested_field_name = "cf_#{custom_field.nested_ticket_fields.first.field_display_name}"
      post(:save, construct_params(:columns => ({ :requester => 1, :display_id => 2, :"#{field_name}" => 3, :"#{nested_field_name}" => 4, :ticket_subject => 5 })))
      assert_response(200)
      custom_field.destroy
    end
    it("save for frozen custom fields") do
      custom_field = create_custom_field("custom_field_03119303", "decimal")
      field_name = "cf_#{custom_field.field_display_name}"
      post(:save, construct_params(:columns => ({ :requester => 1, :display_id => 2, :ticket_subject => 3 }), :frozen_columns => ([field_name, "ticket_subject"])))
      assert_response(200)
      custom_field.destroy
    end
    it("list ticket headers for custom number fields with ampersand") do
      begin
        (enable_ember_and_custom_field_translations
        @account.clear_all_ticket_custom_fields
        custom_field = create_custom_field("custom_field_219030921 &", "number")
        field_name = "cf_#{custom_field.field_display_name}"
        post(:save, construct_params(:columns => ({ :requester => 1, :display_id => 2, :"#{field_name}" => 3, :ticket_subject => 4 })))
        assert_response(200)
        get(:show, controller_params)
        assert_response(200)
        header_data = JSON.parse(response.body)["headers"]
        header_data = header_data.find { |h| (h["label"] == "custom_field_219030921 &") }
        expect("custom_field_219030921 &").to(eq(header_data["label"])))
      ensure
        (custom_field.destroy
        disable_ember_and_custom_field_translations)
      end
    end
    it("list ticket headers for custom nested fields with ampersand") do
      begin
        (enable_ember_and_custom_field_translations
        create_ticket_list_headers_with_custom_dependent_field
        get(:show, controller_params)
        assert_response(200)
        header_data = JSON.parse(response.body)["headers"].find do |h|
          (h["label"] == "test_custom_country_&")
        end
        expect("test_custom_country_&").to(eq(header_data["label"]))
        expect("test_custom_state_&").to(eq(header_data["nested"][0]["label"])))
      ensure
        disable_ember_and_custom_field_translations
      end
    end
    it("list ticket headers for custom decimal fields with ampersand") do
      begin
        (enable_ember_and_custom_field_translations
        @account.clear_all_ticket_custom_fields
        custom_field = create_custom_field("custom_field_03119303 &", "decimal")
        field_name = "cf_#{custom_field.field_display_name}"
        post(:save, construct_params(:columns => ({ :requester => 1, :display_id => 2, :ticket_subject => 3, :"#{field_name}" => 4 })))
        assert_response(200)
        get(:show, controller_params)
        assert_response(200)
        header_data = JSON.parse(response.body)["headers"]
        header_data = header_data.find { |h| (h["label"] == "custom_field_03119303 &") }
        expect("custom_field_03119303 &").to(eq(header_data["label"])))
      ensure
        (custom_field.destroy
        disable_ember_and_custom_field_translations)
      end
    end
    it("list ticket headers") do
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      get(:show, controller_params)
      assert_response(200)
      match_json(:headers => headers_response)
      stub_public_api
    end
    it('list headers with feature enable should return is_sortable and sort_key') do
      begin
        stub_private_api
        @account.ticket_fields.all_custom_fields.each(&:destroy)
        get(:show, controller_params)
        assert_response(200)
        response_headers = JSON.parse(response.body)['headers']
        expect(response_headers.sample.key?('is_sortable') && response_headers.sample.key?('sort_key')).to(eq(true))
      end
    end
    it("list headers with personalised view") do
      stub_private_api
      post(:save, construct_params(get_params))
      assert_response(200)
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      get(:show, controller_params)
      assert_response(200)
      stub_public_api
    end
    it("list headers with custom fields in personalised view") do
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      create_dependent_custom_field(["test_custom_country", "test_custom_state", "test_custom_city"])
      fields = get_params
      fields[:columns]["test_custom_country_#{@account.id}"] = 11
      fields[:columns]["test_custom_state_#{@account.id}"] = 12
      fields[:columns]["test_custom_city_#{@account.id}"] = 13
      post(:save, construct_params(fields))
      assert_response(200)
      get(:show, controller_params)
      assert_response(200)
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      stub_public_api
    end
    it('list headers with custom lookup field present for tickets') do
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      create_lookup_field
      get(:show, controller_params)
      assert_response(200)
    ensure
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      stub_public_api
    end
    it('list headers with global custom number field present for tickets') do
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      custom_field = create_custom_field('custom_field_219030684', 'number')
      custom_field.update(prefered_ff_col: 'gf_int_01')
      custom_field.flexifield_def_entry.destroy
      get(:show, controller_params)
      assert_response(200)
    ensure
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      stub_public_api
    end
    it('list headers with global custom decimal field present for tickets') do
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      custom_field = create_custom_field('custom_field_21934984', 'decimal')
      custom_field.update(prefered_ff_col: 'gf_decimal_01')
      custom_field.flexifield_def_entry.destroy
      get(:show, controller_params)
      assert_response(200)
    ensure
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      stub_public_api
    end
    it("should not include urgency impact in headers if feature not present") do
      allow_any_instance_of(Account).to(receive(:urgency_impact_present?).and_return(false))
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      get(:show, controller_params)
      assert_response(200)
      expect(false).to(eq(response.body.include?("urgency")))
      match_json(:headers => headers_response)
      stub_public_api
    end
    it("should not include category fields in headers if feature not present") do
      @account.features.default_category.destroy
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      get(:show, controller_params)
      assert_response(200)
      # Commented as there is another key called ticket_category that comes up in response which is different
      # expect(false).to(eq(response.body.include?("category")))
      expect(false).to(eq(response.body.include?("sub_category")))
      expect(false).to(eq(response.body.include?("item_category")))
      match_json(:headers => headers_response)
      stub_public_api
      @account.features.default_category.create
    end
    it("msp translations for headers") do
      @account.features.msp_plugin.create
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      get(:show, controller_params)
      assert_response(200)
      expect(false).to(eq(response.body.include?("Company")))
      expect(false).to(eq(response.body.include?("Contact")))
      match_json(:headers => headers_response)
      stub_public_api
      @account.features.msp_plugin.destroy
    end
    it("should translate fields if accept locale header present") do
      stub_private_api
      @controller.request.headers["Accept-Language"] = "fr"
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      get(:show, controller_params)
      expect(:fr).to(eq(I18n.locale))
      assert_response(200)
      stub_public_api
    end
    it("default locale should be set if invalid accept locale header present") do
      stub_private_api
      @controller.request.headers["Accept-Language"] = "czxc"
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      get(:show, controller_params)
      expect(:en).to(eq(I18n.locale))
      assert_response(200)
      match_json(:headers => headers_response)
      stub_public_api
    end
    it("should translate fields if accept locale header present for custom fields") do
      stub_private_api
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      create_dependent_custom_field(["test_custom_country", "test_custom_state", "test_custom_city"])
      fields = get_params
      fields[:columns]["test_custom_country_#{@account.id}"] = 11
      fields[:columns]["test_custom_state_#{@account.id}"] = 12
      fields[:columns]["test_custom_city_#{@account.id}"] = 13
      post(:save, construct_params(fields))
      assert_response(200)
      @controller.request.headers["Accept-Language"] = "fr"
      get(:show, controller_params)
      assert_response(200)
      expect(:fr).to(eq(I18n.locale))
      @account.ticket_fields.all_custom_fields.each(&:destroy)
      stub_public_api
    end
    it("should save ticket personalised columns view with 21 columns") do
      begin
        (params = get_params
        db1 = create_custom_field_dropdown(Faker::Lorem.words.first, ["choice 1"])
        db2 = create_custom_field_dropdown(Faker::Lorem.words.first, ["choice 2"])
        db3 = create_custom_field_dropdown(Faker::Lorem.words.first, ["choice 3"])
        more_valid_columns = { :priority => 11, :assigned_to => 12, :created_at_date => 13, :updated_at_date => 14, :due_date => 15, :closed_at_date => 16, :impact => 17, :urgency => 18, :"#{db1.name}" => 19, :"#{db2.name}" => 20, :"#{db3.name}" => 21 }
        params[:columns].merge!(more_valid_columns)
        post(:save, construct_params(params))
        assert_response(200))
      ensure
        (db1.destroy
        db2.destroy
        db3.destroy)
      end
    end
    context 'personalised columns with skill params' do
      before do
        allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
        setup
        key = (Itil::RedisKeys::URGENCY_IMPACT_KEY % { account_id: @account.id })
        set_tickets_redis_key(key, true, false)
        @account.features.default_category.create unless @account.features_included?(:default_category)
      end
      it 'ticket personalised columns views with skill when fully configured' do
        allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(true)
        params = get_params
        params[:columns][:skill_name] = 11
        post(:save, construct_params(params))
        assert_response(200)
        expect(controller.send('load_personalised_columns').data_set.deep_symbolize_keys).to(eq(params))
      end

      it 'ticket personalised columns views without skill when not fully configured' do
        allow_any_instance_of(Account).to receive(:agent_skills_configured?).and_return(false)
        params = get_params
        post(:save, construct_params(params))
        assert_response(200)
        saved_columns = controller.send('load_personalised_columns').data_set.deep_symbolize_keys
        expect(saved_columns[:columns]).not_to have_key(:skill_name)
      end
    end
    def wrap_cname(params = {})
      { :ticket => params }
    end
    def get_params
      { :columns => ({ :requester => 1, :ticket_subject => 2, :display_id => 2, :state => 3, :sla_status => 4, :department_name => 5, :source => 6, :status => 7, :category => 8, :sub_category => 9, :item_category => 10 }) }
    end
    private
    def create_ticket_list_headers_with_custom_dependent_field
      @account.clear_all_ticket_custom_fields
      @account.ticket_fields.find_by(:name => "test_custom_country_&_1")&.destroy
      custom_field = create_dependent_custom_field(["test_custom_country_&", "test_custom_state_&", "test_custom_city_&"])
      data_set = { :columns => ({ :requester => 1, :display_id => 2, :"cf_#{custom_field.field_display_name}" => 3, :"cf_#{custom_field.nested_ticket_fields.first.field_display_name}" => 4, :ticket_subject => 5 }) }
      @account.personalised_columns_views.where(:user_id => @agent.id).destroy_all
      personalised_view = @account.personalised_columns_views.new
      personalised_view.user_id = @agent.id
      personalised_view.filter_id = 3
      personalised_view.filter_type_id = 3
      personalised_view.data_set = data_set
      personalised_view.save
    end
    def enable_ember_and_custom_field_translations
      @account.features.custom_translations.create
    end
    def disable_ember_and_custom_field_translations
      @account.features.custom_translations.destroy
    end
  end
end
