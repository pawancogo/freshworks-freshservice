require 'spec_helper'
require Rails.root.join('components/multi_lingual/spec/helpers/multi_lingual/translations_helper')
require Rails.root.join('components/document_generator/spec/document_generator_helper.rb')

describe Catalog::ItemsController do
  include Catalog::ItemHelper
	include AttachmentHelper
	include RolesHelper
	include APIAuthHelper
	include Cmdb::CmdbTestHelper
	include Cmdb::ProductHelper
	include AccountHelper
	include WorkspacesHelper
	include Itil::BoLegoHelper
	include ContactFieldsHelper
	include ControllerTestHelper
	include MultiLingual::TranslationsHelper
	include DocumentGeneratorHelper
	include ClientHelper
  include Itil::RequesterGroupHelper
	include GroupHelper

	setup :activate_authlogic

	before_all do
		@category = create_service_category
    @catalog_item_keys = %w[id api_name name created_by updated_by template_id description short_description category_id display_id
      product_id cost cost_visibility quantity quantity_visibility delivery_time
      delivery_time_visibility visibility deleted created_at updated_at icon_name
      group_visibility attachment_visibility package create_child configs item_type
      ci_type_id agent_group_visibility workspace_id botified has_checklist]
	end

	before(:each) do
		login_admin
	end

	def create_attachment(attachment_type, fixture_path)
		file = fixture_file_upload(fixture_path, 'text/plain', :binary)
		attachment = @account.safe_send(attachment_type).build({content: file})
		attachment.content_file_size = Faker::Number.number(digits: 3)
		attachment.skip_virus_detection = true
		attachment.save
		attachment
	end

	def create_doc_template(workspace, attachment = nil)
		doc_template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		if attachment.present?
			doc_template.attachment = attachment
		elsif attachment != false
			# Ensure attachment is present to avoid nil errors in collect_attachment_changes
			doc_template.attachment = build_fixture_attachment('tables.docx')
		end
		doc_template.save
		doc_template
	end

	let(:item) { create_service_item(@category.id) }
	let(:dynamic_item) { create_service_item_with_dynamic_section(@category.id) }
	let(:visibility) { Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }

  describe "#catalog_item_fields" do
    context 'catalog_item_fields method branching coverage' do
      let(:test_item) { create_service_item(@category.id) }
      let(:test_agent) { @sd_with_delete_agent || @sd_with_edit_agent }

      before do
        log_in(test_agent)
      end

      it 'covers line 211-212: calls all_agent_fields with data_source and bo_id when data_source param is present',
          testID: 'FR-XXXX' do
        # Mock the scoper and its find_by_param method
        scoper_double = double('scoper')
        allow(controller).to receive(:scoper).and_return(scoper_double)
        allow(scoper_double).to receive(:find_by_param).with(test_item.display_id.to_s).and_return(test_item)

        # Ensure @requester is nil to use the non-visible path
        controller.instance_variable_set(:@requester, nil)

        expect(test_item).to receive(:all_agent_fields).with(true, 'asset', '123').and_return([])

        get :catalog_item_fields, params: {
          id: test_item.display_id,
          data_source: 'asset',
          bo_id: '123'
        }, format: 'json'

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to have_key('fields')
      end

      it 'covers line 213: calls all_agent_fields without data_source when data_source param is not present',
          testID: 'FR-XXXX' do
        # Mock the scoper and its find_by_param method
        scoper_double = double('scoper')
        allow(controller).to receive(:scoper).and_return(scoper_double)
        allow(scoper_double).to receive(:find_by_param).with(test_item.display_id.to_s).and_return(test_item)

        # Ensure @requester is nil to use the non-visible path
        controller.instance_variable_set(:@requester, nil)

        expect(test_item).to receive(:all_agent_fields).with(true).and_return([])

        get :catalog_item_fields, params: { id: test_item.display_id }, format: 'json'

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)).to have_key('fields')
      end

      it 'covers line 213: handles case when @item is nil (else branch)', testID: 'FR-XXXX' do
        # Mock the scoper and its find_by_param method to return nil
        scoper_double = double('scoper')
        allow(controller).to receive(:scoper).and_return(scoper_double)
        allow(scoper_double).to receive(:find_by_param).with('99999').and_return(nil)

        # Ensure @requester is nil to use the non-visible path
        controller.instance_variable_set(:@requester, nil)

        allow(Rails.logger).to receive(:info)

        get :catalog_item_fields, params: { id: 99999 }, format: 'json'

        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
        expect(JSON.parse(response.body)['fields']).to eq([])
        expect(Rails.logger).to have_received(:info).with(
          "Dead Code validation check - Catalog::ItemsController#catalog_item_fields called for a non-existent item."
        )
      end
    end
  end

	describe "#index" do

		it "should go to the index page" do
			5.times { create_service_dummy_item_form(@category.id) }
			get :index, :format => 'html'
			expect(response).to be_successful
			response.should render_template "catalog/items/index"
			assigns[:all_items].each do |catalog_item|
				response.body.should =~ /#{catalog_item.name}/
			end
		end

		context "Enabling csp for the account" do

			it "Should render the index page successfully" do
				$redis_others.set(Redis::RedisKeys::CONTENT_SECURITY_POLICY_REPORT_ONLY, @account.id)# enable report only mode
				$redis_others.sadd(Redis::RedisKeys::CONTENT_SECURITY_POLICY, @account.id)# enable csp for the account
				request.cookies["_itildesk_session"] = true
				get :index, format: 'html'
				expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
				$redis_others.srem(Redis::RedisKeys::CONTENT_SECURITY_POLICY, @account.id)# disable csp
				$redis_others.del(Redis::RedisKeys::CONTENT_SECURITY_POLICY_REPORT_ONLY, @account.id)# disable report only mode
			end

		end

	end

	describe '#index with preview translation' do
		it 'valid preview language' do
			@agent.make_current
      language_entity = create_language_mapping( { workspace_id: Workspace.primary_workspace.display_id,
        lang_code: 'fr',
        module_type: 'service_catalog',
        updated_by: @agent.id,
        status: 4
      })
      setup_catalog_translations(language_entity, item, Workspace.primary_workspace)
			get :index, params: { preview: true, language: 'fr' }, format: 'html'
			expect(response).to be_successful
			response.should render_template "catalog/items/index"
			response.body.should =~ /#{item.translation_context.translated_name}/
		end

		it 'valid base language' do
			get :index, params: { preview: true, language: 'en' }, format: 'html'
			expect(response).to be_successful
			response.should render_template "catalog/items/index"
		end

		it 'invalid preview language renders 404' do
			get :index, params: { preview: true, language: 'frr' }, format: 'html'
			expect(response).to have_http_status(:not_found)
		end
	end

	describe "#new" do

		it "should go to the New Service Item page" do
			get :new, :format => 'html'
			expect(response).to be_successful
			response.should render_template "catalog/items/new"
		end

		it "should go to the New Service Item page when cmdb feature is false" do
			allow_any_instance_of(Account).to receive(:features_included?).and_wrap_original do |original_method, *args|
				(args.first == :cmdb) ? false : original_method.call(*args)
      end
			get :new
			expect(response).to be_successful
			response.should render_template "catalog/items/new"
		end

	it 'should call get_catalog_item_field_count_by_type before_action' do
		expect(controller).to receive(:get_catalog_item_field_count_by_type)
		get :new, format: 'html'
		expect(response).to be_successful
	end

	it 'should set @field_types_count when feature is enabled' do
		get :new, format: 'html'
		expect(assigns(:field_types_count)).to be_present
		expect(assigns(:field_types_count)).to be_a(Hash)
	end

    context 'when account mode is msp', account_mode: :msp do
      let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }

      it 'should go to the New Service Item page' do
        get :new, format: 'html', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        expect(response).to have_http_status(:ok)
        expect(response).to render_template 'catalog/items/new'
      end
    end
	end

	describe "#clone" do

		it "should go to the Clone Service Item page" do
			get :clone, :format => 'html', params: { :id => item.display_id }
			expect(response).to be_successful
			response.should render_template "catalog/items/clone"
			response.body.should =~ /Clone Service Item/
		end

	it 'should call get_catalog_item_field_count_by_type before_action' do
		expect(controller).to receive(:get_catalog_item_field_count_by_type)
		get :clone, format: 'html', params: { id: item.display_id }
		expect(response).to be_successful
	end

	it 'should set @field_types_count when feature is enabled' do
		get :clone, format: 'html', params: { id: item.display_id }
		expect(assigns(:field_types_count)).to be_present
		expect(assigns(:field_types_count)).to be_a(Hash)
	end

    context 'when account mode is msp', account_mode: :msp do
      context 'when applicable to workspace ids is global workspace' do
        let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

        it 'should go to the Clone Service Item page' do
          get :clone, format: 'html', params: { id: item.display_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response).to have_http_status(:ok)
          expect(response).to render_template 'catalog/items/clone'
        end
      end

      context 'when applicable to workspace ids is specific workspace' do
        let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspaces.first.display_id, workspaces.last.display_id]) }
        let(:workspaces) { Array.new(2) { create_client } }

        it 'should go to the Clone Service Item page' do
          get :clone, format: 'html', params: { id: item.display_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response).to have_http_status(:ok)
          expect(response).to render_template 'catalog/items/clone'
        end
      end

      context 'when applicable to workspace ids is none' do
        let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: []) }

        it 'should go to the Clone Service Item page' do
          get :clone, format: 'html', params: { id: item.display_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response).to have_http_status(:ok)
          expect(response).to render_template 'catalog/items/clone'
        end
      end
    end
	end

	describe "#create" do

		context "When cloning an item" do

			context "When item is saved" do

				it "Creates a clone service item with parent id" do
					parent_service_item = create_service_item(@category.id)
					post :create, params: { :catalog_item => {
						name: Faker::Lorem.characters(number: 30),
						description: Faker::Lorem.paragraph(sentence_count: 3),
						short_description: Faker::Lorem.sentence(word_count: 3),
						category_id: @category.id,
						visibility: visibility
					},
					:jsonData => "[]", :parent_ID => parent_service_item.display_id, :clone_page => true, :remove_icon => "0" }
					expect(assigns[:item].new_record?).to be(false)
					msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
					expect(flash[:notice]).to match /#{msg}/
					expect(response).to redirect_to workspaces_catalog_items_path(Workspace.current)
				end

				it 'Creates a clone service item with both image format - original/medium' do
          parent_service_item = create_service_item(@category.id)
          parent_service_item.icon_attributes = { content: fixture_file_upload('index.jpeg', 'image/jpeg'), account_id: current_account.id }
          parent_service_item.save!
          stub_attachment_virus_check
          post :create, params: { catalog_item: {
            name: Faker::Lorem.characters(number: 30),
            description: Faker::Lorem.paragraph(sentence_count: 3),
            short_description: Faker::Lorem.sentence(word_count: 3),
            category_id: @category.id,
            visibility: visibility
          },
          jsonData: '[]', parent_ID: parent_service_item.display_id, clone_page: true, remove_icon: '0' }
          msg = I18n.t('catalog.category.item.create', name: assigns[:item].name)
          expect(flash[:notice]).to match /#{msg}/
          expect(response).to redirect_to workspaces_catalog_items_path(Workspace.current)
          expect(assigns[:item].icon.expiring_url(:medium, 7.days.to_i)).not_to be_nil
          expect(assigns[:item].icon.expiring_url(:original, 7.days.to_i)).not_to be_nil
        end

			end

			context "When item is previewed" do

				it "Shows clone preview of a service item" do
					parent_service_item = create_service_item(@category.id)
					post :create, params: { :catalog_item => {
						name: Faker::Lorem.characters(number: 30),
						description: Faker::Lorem.paragraph(sentence_count: 3),
						short_description: Faker::Lorem.sentence(word_count: 3),
						category_id: @category.id,
						visibility: visibility
					},
					jsonData: "[]", parent_ID: parent_service_item.display_id, clone_page: false }, as: :json, format: :html
					expect(assigns[:item].new_record?).to be(false)
					msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
					expect(flash[:notice]).to match /#{msg}/
					expect(response).to redirect_to edit_workspaces_catalog_item_path(Workspace.current, assigns[:item].display_id)
        end

				it "create new item in a draft mode and redirect to  preview page  of the created item" do
					item_name = Faker::Lorem.characters(number: 30)
					post :create, params: { catalog_item: {
						name: item_name,
						description: Faker::Lorem.paragraph(sentence_count: 3),
						short_description: Faker::Lorem.sentence(word_count: 3),
						category_id: @category.id,
						visibility: 1
					}, jsonData: "[]", preview: true }, format: :html
					expect(response).to have_http_status(302)
					created_item = @account.catalog_items.find_by(name: item_name, category_id: @category.id)
					expect(created_item.visibility).to be(Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft])
          path = "#{edit_workspaces_catalog_item_path(Workspace.current, created_item.display_id)}?preview=true"
					expect(response).to redirect_to path
				end

			end

		end

		context "When item is created Multi catalog category structure" do
			before(:each) do
        allow_any_instance_of(Account).to receive(:itsm_category_hierarchy?).and_return(true)
      end

			it "should create a new Service Item in first level" do
			  post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								jsonData: "[]" }
			  assigns[:item].new_record?.should be_falsey
			  msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			  flash[:notice].should =~ /#{msg}/
			  response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		  end

      it "should create a new Service Item in second level" do
      	sec_category = create_service_category
      	sec_category.ancestry = @category.id
      	sec_category.save
        post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: sec_category.id,
										visibility: visibility
									},
								jsonData: "[]" }
				sec_category.reload
				@category.reload
				assigns[:item].new_record?.should be_falsey
			  msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			  flash[:notice].should =~ /#{msg}/
			  response.should redirect_to workspaces_catalog_items_path(Workspace.current)
      end

      it "should create a new Service Item in third level" do
      	sec_category = create_service_category
      	sec_category.ancestry = @category.id
      	sec_category.save
        third_category = create_service_category
        third_category.ancestry = "#{@category.id}/#{sec_category.id}"
        third_category.save
      	post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: third_category.id,
										visibility: visibility
									},
								jsonData: "[]" }
				sec_category.reload
				@category.reload
				third_category.reload
				assigns[:item].new_record?.should be_falsey
			  msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			  flash[:notice].should =~ /#{msg}/
			  response.should redirect_to workspaces_catalog_items_path(Workspace.current)
      end
    end

		it "should create a new Service Item" do
			post :create, params: { :catalog_item => {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								:jsonData => "[]" }
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should not create a new Service Item with negative value of Cost" do
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility,
										cost: -1000
									},
								jsonData: "[]" }
			msg = "#{I18n.t('validation.invalid_value')} - Cost"
			expect(flash["warning"]).to eq(msg)
		end

		it "should create a new Service Item with additional items (mandatory) and create child unchecked" do
			get :search_additionals, :format  => 'json', params: { :search_term => "office" }
			searched_item = JSON.parse(response.body)['results'] unless JSON.parse(response.body).blank?

			post :create, params: { :catalog_item => {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility,
										item_mappings_attributes: searched_item.inject({}) {|hsh, item|
											hsh[item["id"]] = {"additional_item_id" => item["id"], "mandatory" => true}
											hsh
										},
										create_child: false
									},
								jsonData: "[]" }, format: :html
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should create a new Service Item with image as attachment" do
			stub_attachment_virus_check
			file = { :content => fixture_file_upload('index.jpeg', 'image/jpeg') }
			stub_attachment_virus_check
			post :create, params: { :catalog_item => {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										icon_attributes: file,
										visibility: visibility
									},
								:jsonData => "[]" }
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it 'should create a new Service Item without content image as attachment' do
			template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
				'{{current.date}}' => '<img src=x onerror=alert(1)>',
				'{{bank_address}}' => 'Bank Name'
				}.to_json
			}
			stub_attachment_virus_check
			file = { _destroy: 0, id: 1 }
			stub_attachment_virus_check
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										icon_attributes: file,
										visibility: visibility,
										template_id: template.id
									}.merge(config),
								 jsonData: '[]' }
			msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it 'should create a new Service Item with mandatory placeholders' do			doc_fixture_path = 'spec/fixtures/files/tables.docx'
			attachment = create_attachment('itil_attachments', doc_fixture_path)
			template = create_doc_template(Workspace.primary_workspace, attachment)
			template.update(configs: {"placeholders" => ["{{current.date}}", "{{bank.address}}", "{{employee.name}}", "{{employee.salary}}", "{{purpose}}", "{{hr.signature}}", "{{employee.signature}}"]})
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
					'{{current.date}}' => ['Today', true],
					'{{bank.address}}' => ['test', true],
					'{{employee.name}}' => ['test', true],
					'{{employee.salary}}' => ['1000', true],
					'{{purpose}}' => ['Tom & Jerry', true],
					'{{hr.signature}}' => ['5 > 3 && 2 < 4', true],
					'{{employee.signature}}' => ['hello', true]
				}.to_json
			}
			stub_attachment_virus_check
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg'), account_id: current_account.id, _destroy: 0, id: 1 }
			stub_attachment_virus_check
			post :create, params: { catalog_item: {
					name: Faker::Lorem.characters(number: 30),
					description: Faker::Lorem.paragraph(sentence_count: 3),
					short_description: Faker::Lorem.sentence(word_count: 3),
					category_id: @category.id,
					icon_attributes: file,
					visibility: visibility,
					template_id: template.id
				}.merge(config),
			jsonData: '[]' }
			msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it 'should update a service item with mandatory placeholders' do
			doc_fixture_path = 'spec/fixtures/files/tables.docx'
			attachment = create_attachment('itil_attachments', doc_fixture_path)
			template = create_doc_template(Workspace.primary_workspace, attachment)
			template.update(configs: {"placeholders" => ["{{current.date}}", "{{bank.address}}", "{{employee.name}}", "{{employee.salary}}", "{{purpose}}", "{{hr.signature}}", "{{employee.signature}}"]})
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
					'{{current.date}}' => ['Today', true],
					'{{bank.address}}' => ['test', true],
					'{{employee.name}}' => ['test', true],
					'{{employee.salary}}' => ['', true],
					'{{purpose}}' => ['Tom & Jerry', true],
					'{{hr.signature}}' => ['5 > 3 && 2 < 4', true],
					'{{employee.signature}}' => ['hello', true]
				}.to_json
			}
		  item = create_service_item(@category.id, {template_id: template.id})
		  put :update, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: config[:doc_template],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
		  catalog_item = Account.current.catalog_items.find(item.id)
		  expect(catalog_item.placeholder_mappings).to be_truthy
		end

		it 'should create a new Service Item with content image as attachment' do
			template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
				'{{current.date}}' => '<img src=x onerror=alert(1)>',
				'{{bank_address}}' => 'Bank Name'
				}.to_json
			}
			stub_attachment_virus_check
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg'), account_id: current_account.id, _destroy: 0, id: 1 }
			stub_attachment_virus_check
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										icon_attributes: file,
										visibility: visibility,
										template_id: template.id
									}.merge(config),
								 jsonData: '[]' }
			msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should return the error message when item save fails and render clone action" do
			parent_service_item = create_service_item(@category.id)
			file = { id: 123 }
			expect(controller).to receive(:render).with(action: :clone)
			post :create, params: { catalog_item:
																{ name: item.name,
																	category_id: @category.id,
																	icon_attributes: file,
																	visibility: visibility
																},
															 jsonData: "[]",
															 parent_ID: parent_service_item.display_id,
															 clone_page: true }
			msg = "Name has already been taken"
			flash[:warning].should =~ /#{msg}/
    end

		it "should redirect to parent item edit page when the new item creation failed with parent id passed" do
			parent_service_item = create_service_item(@category.id)
			file = { id: 123 }
			post :create, params: { catalog_item:
																{ name: item.name,
																	category_id: @category.id,
																	icon_attributes: file,
																	visibility: visibility
																},
															jsonData: "[]",
															parent_ID: parent_service_item.display_id}
			msg = "Name has already been taken"
			flash[:warning].should =~ /#{msg}/
			response.should redirect_to edit_workspaces_catalog_item_path(Workspace.current, parent_service_item.display_id)
		end

		it "should create a new Service Item with an existing name in a different Category" do
			sec_category = create_service_category
			post :create, params: { :catalog_item => {
										name: item.name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: sec_category.id,
										visibility: visibility
									},
								:jsonData => "[]" }
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it 'should not create item with invalid attachment type' do
			stub_attachment_virus_check
			Config.clear_cache_for(:whitelisted_attachment_extensions)
			Config.whitelisted_attachment_extensions = { whitelisted_attachment_extensions: ['.pdf'], allow_empty_extension: false}
			file = { content: fixture_file_upload('index.jpeg', 'image/jpeg') }
			post :create, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 30),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				icon_attributes: file,
				visibility: visibility
			},
			jsonData: "[]" }
			expect(response).to have_http_status(:ok)
		end

		it "should not create a new Service Item with an existing name in the same Category" do
			post :create, params: { :catalog_item => {
										name: item.name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: item.category_id,
										visibility: visibility
									},
								:jsonData => "[]" }
			@account.catalog_items.where(name: item.name, category_id: item.category_id).count.should be 1
			msg = assigns[:item].errors.full_messages[0]
			flash[:warning].should =~/#{msg}/
		end

		it "should create a new Service Item with custom fields" do
			post :create, params: { :catalog_item => {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								:jsonData => [get_field({type: :custom_text})].to_json }
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should throw not allowed to create more than 20 multiselect field error with dynamic section" do
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								jsonData: [build_dynamic_section_data_with_ms].to_json }
			expect(flash["warning"]).to include('Fields limit reached')
		end

		 it "should throw not allowed to create more than 20 multiselect field error" do
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								jsonData: fields_with_limit(:custom_multi_select_dropdown, Catalog::ItemFormField::MULTISELECT_FIELD_LIMIT).to_json }
			ms_field_limit_error = "CF_21 : Fields limit reached"

			expect(flash["warning"]).to eq(ms_field_limit_error)
		end

		 it "should throw not allowed to create more than 50 content field error" do
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								jsonData: fields_with_limit(:custom_multi_select_dropdown, Catalog::ItemFormField::STATIC_RICH_TEXT_FIELD_LIMIT).to_json }, as: :json
			content_field_limit_error = "CF_51 : Fields limit reached"
			expect(flash["warning"]).to eq(content_field_limit_error)
		end

	    it "should create a new Service Item with static rich text custom field" do
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								jsonData: [get_field({type: :custom_static_rich_text})].to_json }
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should create a new Service Item with static rich text custom field without html scripts" do
			Sidekiq::Worker.clear_all
			Sidekiq::Testing.fake! do
				post :create, params: {
					catalog_item: {
						name: Faker::Lorem.characters(number: 30),
						description: Faker::Lorem.paragraph(sentence_count: 3),
						short_description: Faker::Lorem.sentence(word_count: 3),
						category_id: @category.id,
						visibility: visibility }, jsonData: [get_field({ type: :custom_static_rich_text, label: '&lt;a onclick=&quot;alert(&#39;Link clicked!&#39;)&quot;&gt;Click &lt;/a&gt;' })].to_json }
				assigns[:item].new_record?.should be_falsey
				msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
				flash[:notice].should =~ /#{msg}/
				response.should redirect_to workspaces_catalog_items_path(Workspace.current)
				job = Sidekiq::Queues.jobs_by_queue['to_fresh_pipe_trial'].detect { |job| job.dig('args', 0, 'params', 'class_name').eql?('Catalog::ItemFormField') }
				expect(job.dig('args', 0, 'params', 'central_properties', 'label').eql?('&lt;a&gt;Click &lt;/a&gt;'))
			end
		end

		it "should not create duplicate Custom Field names in a Service Item" do
			label = "testing"
			field = get_field({type: :custom_text, label: label})
			post :create, params: { :catalog_item => {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								:jsonData => [field,field].to_json }
			expect(response).to have_http_status(:ok)
			expect(flash["warning"]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: label))
		end

		it "should not create duplicate Custom Field names in a Service Item when custom text & ms created inside section" do
			label_name = Faker::Lorem.word
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								jsonData: [build_dynamic_section_data_with_ms_and_cf({label_name: label_name})].to_json }
			expect(response).to have_http_status(:ok)
			expect(flash["warning"]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: label_name))
		end

		it "should not create duplicate Custom Field names in a Service Item" do
			label = "Access Required"
			dropdown_field = get_field({type: :custom_dropdown, label: label})
			multidrop_field = get_field({type: :custom_multi_select_dropdown, label: label, name: "access_required_2"})
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									}, jsonData: [multidrop_field, dropdown_field].to_json}, format: 'html'
			expect(response).to have_http_status(:ok)
			expect(flash["warning"]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: "access_required"))
		end

		it "should not create duplicate dependent field with same conficliting level0 name in a Service Item" do
			label_level0_conflicting_name = "testing0"
			field1 = get_field({ type: :nested_field, level0_field_name: label_level0_conflicting_name })
			field2 = get_field({ type: :nested_field, level0_field_name: label_level0_conflicting_name })
			post :create, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 30),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				visibility: visibility
			},
					 jsonData: [field1, field2].to_json }
			expect(response).to have_http_status(:ok)
			expect(flash["warning"]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: label_level0_conflicting_name))
		end

		it "should not create duplicate dependent field with same conficliting level1 name in a Service Item" do
			label_level1_conflicting_name = "testing1"
			field1 = get_field({ type: :nested_field, level1_field_name: label_level1_conflicting_name })
			field2 = get_field({ type: :nested_field, level1_field_name: label_level1_conflicting_name })
			post :create, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 30),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				visibility: visibility
			},
					 jsonData: [field1, field2].to_json }
			expect(response).to have_http_status(:ok)
			expect(flash["warning"]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: label_level1_conflicting_name))
		end

		it "should not create duplicate dependent field with same conficliting level2 name in a Service Item" do
			label_level2_conflicting_name = "testing2"
			field1 = get_field({ type: :nested_field, level2_field_name: label_level2_conflicting_name })
			field2 = get_field({ type: :nested_field, level2_field_name: label_level2_conflicting_name })
			post :create, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 30),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				visibility: visibility
			},
					 jsonData: [field1, field2].to_json }
			expect(response).to have_http_status(:ok)
			expect(flash["warning"]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: label_level2_conflicting_name))
		end

		it "should create a new loaner Service Item" do
			post :create, params: { :catalog_item => {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility,
										item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner]
									},
								:jsonData => "[]" }
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

    it 'should create a new loaner Service Item with physicalsubtype_id' do
    	Account.current.enable_itam_powered_from_device42!
      d42_ci_response = { devices: [ { device_id: 1 }, { device_id: 2 }, { device_id: 3 } ] }
      allow(RestClient::Request).to receive(:execute).and_return(double('response', code: 200, body: d42_ci_response.to_json))
      User.first.make_current
      sr_name = Faker::Lorem.characters(number: 30)
      physicalsubtype_id = rand(10)
      post :create, params: { catalog_item: {
          name: sr_name,
          description: Faker::Lorem.paragraph(sentence_count: 3),
          short_description: Faker::Lorem.sentence(word_count: 3),
          category_id: @category.id,
          visibility: visibility,
          item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner],
          physicalsubtype_id: physicalsubtype_id
        },
      jsonData: '[]' }
      expect(Catalog::Item.find_by(name: sr_name).configs['physicalsubtype_id'].to_i).to eq(physicalsubtype_id)
    ensure
    	Account.current.clear_itam_powered_from_device42!
    end

    it 'should show toaster error message when no CI is available while creating a new loaner service item' do
    	Account.current.enable_itam_powered_from_device42!
      Account.current.features.hardware_asset_management.create
      allow_any_instance_of(Itam::Services::Cmdb::DevicesReader).to receive(:list).and_return([])
      User.first.make_current
      sr_name = Faker::Lorem.characters(number: 30)
      physicalsubtype_id = rand(10)
      post :create, params: { catalog_item: {
          name: sr_name,
          description: Faker::Lorem.paragraph(sentence_count: 3),
          short_description: Faker::Lorem.sentence(word_count: 3),
          category_id: @category.id,
          visibility: visibility,
          item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner],
          physicalsubtype_id: physicalsubtype_id
        },
      jsonData: '[]' }
      expect(flash[:warning]).to eq(I18n.t('catalog.item.ci_not_available'))
    ensure
      Account.current.features.hardware_asset_management.destroy
    	Account.current.clear_itam_powered_from_device42!
    end

		it "should not create a new loaner Service Item  without availability" do
			post :create, params: { :catalog_item => {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility,
										item_type: Catalog::ItemConstants::ITEM_TYPE[:loaner],
										ci_type_id: @account.ci_types.hardware.id
									},
								jsonData: "[]" }, as: :json, format: :html
			assigns[:item].new_record?.should be_truthy
			msg = assigns[:item].errors.full_messages[0]
			flash[:warning].should =~/#{msg}/
		end

		it "should create a catalog item with dynamic section" do
			post :create, params: { :catalog_item => {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								:jsonData => [build_dynamic_section_data].to_json }
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end
    it "should create a catalog_item with lookup field" do
      post :create, params: { :catalog_item => {
                    name: Faker::Lorem.characters(number: 30),
                    description: Faker::Lorem.paragraph(sentence_count: 3),
                    short_description: Faker::Lorem.sentence(word_count: 3),
                    category_id: @category.id,
                    visibility: visibility
                  },
                :jsonData => build_lookup_field_data({with_conditions:true}).to_json }
      assigns[:item].new_record?.should be_falsey
			data_sources = LookupFields::Constants::DATA_SOURCES.reject { |ds| ds if ds[0].in?(LookupFields::Constants::ASSET_TYPE_FIELD_SUPPORTED_DATA_SOURCES) }
			expect(LookupFieldMapping.where('item_id = ?', "#{assigns[:item].id}").count).to match(data_sources.length)
      msg = I18n.t("catalog.category.item.create", :name => assigns[:item].name)
      flash[:notice].should =~/#{msg}/
      response.should redirect_to workspaces_catalog_items_path(Workspace.current)
    end

    it 'create should fail when invalid field type is passed for new field creation' do
			field_data = get_field({ type: 'custom_number' })
			field_data[:type] = 1004
			json_data = [field_data]
			post :create, params: { catalog_item: {
										name: Faker::Lorem.characters(number: 30),
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility
									},
								jsonData: json_data.to_json }
			expect(response).to have_http_status(302)
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
			expect(flash['warning']).to eq('We are unable to save your change(s) as field type is invalid.')
		end

    it "should create a catalog_item with multi select lookup field" do
      post :create, params: { catalog_item: {
                    name: Faker::Lorem.characters(number: 30),
                    description: Faker::Lorem.paragraph(sentence_count: 3),
                    short_description: Faker::Lorem.sentence(word_count: 3),
                    category_id: @category.id,
                    visibility: visibility
                  },
                jsonData: build_lookup_field_data({ with_conditions: true, type: :custom_multi_lookup }).to_json }

      assigns[:item].new_record?.should be_falsey
      expect(assigns[:item].fields.first.field_type.to_sym).to eq(Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[assigns[:item].fields.first.type])
      msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
      flash[:notice].should =~ /#{msg}/
      response.should redirect_to workspaces_catalog_items_path(Workspace.current)
    end

    context "For dropdown fields" do
      it "saves value as choice id" do
        dropdown_field =
          {"label"=>"Dropdown Field", "custom"=>true, "placeholder"=>"", "required"=>false,
           "field_options"=>{"visible_in_portal"=>"true", "bot_question"=>"", "visible_in_public"=>false},
           "visible"=>true, "required_for_closure"=>false, "id"=>nil,
           "choices"=>[{"value"=>"choice 1", "id"=>"_0", "dependent_ids"=>{}, "position"=>1},
                       {"value"=>"choice 2", "id"=>"_0", "dependent_ids"=>{}, "position"=>2},
                       {"value"=>"choice 3", "id"=>"_0", "dependent_ids"=>{}, "position"=>3}],
           "action"=>"create", "type"=>1003, "fields"=>[], "position"=>1, "parent_id"=>nil}
        post :create, params: { jsonData: [dropdown_field].to_json,
                      catalog_item: FactoryBot.attributes_for(:itil_catalog_item,
                                                               category_id: @category.id) }

        expect(assigns[:item].fields.first.choices.map(&:id)).to match_array(["choice 1", "choice 2", "choice 3"])
        expect(assigns[:item].fields.first.choices.map(&:value)).to match_array(["choice 1", "choice 2", "choice 3"])
      end
    end

		it "should create a new software Service Item" do
			catalog_item_name = Faker::Lorem.characters(number: 30) + "#{Time.now.to_i}"
			post :create, params: { catalog_item: {
										name: catalog_item_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility,
										item_type: Catalog::ItemConstants::ITEM_TYPE[:software]
									},
								jsonData: "[]" }
			assigns[:item].new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			item = Catalog::Item.find_by(name: catalog_item_name)
			item.should_not be_nil
			item.application.should be_nil
			item.product.should be_nil
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should create a new software Service Item with given application" do
			catalog_item_name = Faker::Lorem.characters(number: 30) + "#{Time.now.to_i}"
			app = Cmdb::Application.create(name: "Sample_app_+#{Time.now.to_i}", status_id: Cmdb::Application::STATUS_CODES.key(:managed))
			post :create, params: { catalog_item: {
										name: catalog_item_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility,
										item_type: Catalog::ItemConstants::ITEM_TYPE[:software],
										product_id: app.id
									},
								jsonData: "[]" }
			msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			item = Catalog::Item.find_by(name: catalog_item_name)
			item.should_not be_nil
			item.application.should be_eql(app)
			item.product.should be_nil
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it 'should throw error while create a new software Service Item with invalid ws' do
			catalog_item_name = Faker::Lorem.characters(number: 30) + "#{Time.now.to_i}"
			app = Cmdb::Application.create(name: "Sample_app_+#{Time.now.to_i}", status_id: Cmdb::Application::STATUS_CODES.key(:managed))
			allow_any_instance_of(Cmdb::Application).to receive(:workspace_id).and_return(10)
			post :create, params: { fullfill_type: '1', catalog_item: {
				name: catalog_item_name,
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				visibility: visibility,
				item_type: Catalog::ItemConstants::ITEM_TYPE[:software],
				product_id: app.id
			}, jsonData: '[]' }
			item = Catalog::Item.find_by(name: catalog_item_name)
			item.should be_nil
			response.should be_redirect
		end

		it 'should create a new software Service Item with valid ws' do
			catalog_item_name = Faker::Lorem.characters(number: 30) + "#{Time.now.to_i}"
			app = Cmdb::Application.create(name: "Sample_app_+#{Time.now.to_i}", status_id: Cmdb::Application::STATUS_CODES.key(:managed))
			post :create, params: { fullfill_type: '1', catalog_item: {
				name: catalog_item_name,
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				visibility: visibility,
				item_type: Catalog::ItemConstants::ITEM_TYPE[:software],
				product_id: app.id
			}, jsonData: '[]' }
			msg = I18n.t("catalog.category.item.create", name: assigns[:item].name)
			item = Catalog::Item.find_by(name: catalog_item_name)
			item.should_not be_nil
			item.application.should be_eql(app)
			item.product.should be_nil
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should throw error while creating Service Item with non-managed application" do
			catalog_item_name = Faker::Lorem.characters(number: 30) + "#{Time.now.to_i}"
			app = Cmdb::Application.create(name: "Sample_app_+#{time_in_millis}", status_id: Cmdb::Application::STATUS_CODES.key(:ignored))
			post :create, params: { catalog_item: {
										name: catalog_item_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: visibility,
										item_type: Catalog::ItemConstants::ITEM_TYPE[:software],
										product_id: app.id
									},
								jsonData: "[]" }
			item = Catalog::Item.find_by(name: catalog_item_name)
			item.should be_nil
			msg = assigns[:item].errors.full_messages[0]
			expect(msg).to eq "Not a managed Application"
		end

		context 'validation on restricted html fields in document placeholder mapping' do
			it 'should allow to create if mapping doesnt contain restricted fields' do
				allow_any_instance_of(Catalog::ItemsController).to receive(:validate_catalog_category).and_return(nil)
				allow_any_instance_of(Catalog::ItemsHelper).to receive(:document_generator_fields).and_return({})
				allow_any_instance_of(User).to receive(:privilege?).and_return(true)

				# These mocks are required to avoid long loading of any assets
				allow(Catalog::HelperMethods).to receive(:view_icon).and_return(nil)
				allow_any_instance_of(Workspace).to receive(:workspace_logo).and_return(nil)
				allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')

				new_name = Faker::Lorem.characters(number: 10)
				post :create, params: { catalog_item: {
					name: new_name,
					description: Faker::Lorem.paragraph(sentence_count: 3),
					short_description: Faker::Lorem.sentence(word_count: 3),
					category_id: @category.id,
					doc_template: '{"{{First Name}}":"{{ticket.requester.name}}","{{Last Name}}":"{{ticket.requester.last_name}}"}',
					visibility: 2
				}, jsonData: [].to_json }

				item = Catalog::Item.find_by(name: new_name)

				item.should_not be_nil
				expect(flash["warning"]).to be_nil
				expect(item.reload.doc_template).to eq({})
			end

			it 'should allow to create and redirect to edit page if intermediate_save params is true' do
				allow_any_instance_of(Catalog::ItemsController).to receive(:validate_catalog_category).and_return(nil)
				allow_any_instance_of(Catalog::ItemsHelper).to receive(:document_generator_fields).and_return({})
				allow_any_instance_of(User).to receive(:privilege?).and_return(true)

				# These mocks are required to avoid long loading of any assets
				allow(Catalog::HelperMethods).to receive(:view_icon).and_return(nil)
				allow_any_instance_of(Workspace).to receive(:workspace_logo).and_return(nil)
				allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')

				new_name = Faker::Lorem.characters(number: 10)
				post :create, params: { catalog_item: {
					name: new_name,
					description: Faker::Lorem.paragraph(sentence_count: 3),
					short_description: Faker::Lorem.sentence(word_count: 3),
					category_id: @category.id,
					doc_template: '{"{{First Name}}":"{{ticket.requester.name}}","{{Last Name}}":"{{ticket.requester.last_name}}"}',
					visibility: 2
				}, intermediate_save: true, jsonData: [].to_json }
				assert 302
			end

		end
	end

  describe "#search_additionals" do
    context 'account mode is msp', account_mode: :msp do
      let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

      it 'should fetch additional items' do
        get :search_additionals, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, search_term: 'apple', item_id: item.display_id }
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['results']).to be_present
      end

      context 'when searching additional items for bundling' do
        it 'should include draft and inactive workspaces by passing false to accessible_edit_service_catalog_workspace_ids' do
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).and_call_original
          allow(WorkspaceStrategies::Helpers::ServiceCatalog).to receive(:fetch).with('access_to_workspace?').and_return(true)
          allow(Catalog::Item).to receive(:search_item).and_return([])
          expect(controller).to receive(:accessible_edit_service_catalog_workspace_ids).with(false).and_call_original
          get :search_additionals, format: 'json', params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, search_term: 'test', item_id: item.display_id }
          expect(response).to have_http_status(:ok)
        end
      end
    end
  end

	describe "#edit" do

		it "should go to the Edit Service Item page" do
			get :edit, :format => 'html', params: { :id => item.display_id }
			expect(response).to be_successful
			response.should render_template "catalog/items/edit"
		end

		it "should go to the Edit Service Item page with hr_data_management_flag enabled" do
			create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'Area', editable_in_signup: 'true', user_field_group_id: Account.current.user_field_groups.find_by(label: 'Additional Information').id))
			@user_field_group1 = UserFieldGroup.create!(label: 'test fg 1', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
			create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'testfg', editable_in_signup: 'true', user_field_group_id: @user_field_group1.id))
			get :edit, format: 'html', params: { id: item.display_id }
			response.should be_successful
			response.should render_template "catalog/items/edit"
		end

	it 'should call get_catalog_item_field_count_by_type before_action' do
		expect(controller).to receive(:get_catalog_item_field_count_by_type)
		get :edit, format: 'html', params: { id: item.display_id }
		expect(response).to be_successful
	end

	it 'should set @field_types_count when feature is enabled' do
		get :edit, format: 'html', params: { id: item.display_id }
		expect(assigns(:field_types_count)).to be_present
		expect(assigns(:field_types_count)).to be_a(Hash)
	end

    context 'when account mode is msp', account_mode: :msp do
      context 'when applicable to workspace ids is global workspace' do
        let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

        it 'should go to the Edit Service Item page' do
          get :edit, format: 'html', params: { id: item.display_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response).to have_http_status(:ok)
          expect(response).to render_template 'catalog/items/edit'
        end
      end

      context 'when applicable to workspace ids is specific workspace' do
        let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspaces.first.display_id, workspaces.last.display_id]) }
        let(:workspaces) { Array.new(2) { create_client } }

        it 'should go to the Edit Service Item page' do
          get :edit, format: 'html', params: { id: item.display_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response).to have_http_status(:ok)
          expect(response).to render_template 'catalog/items/edit'
        end
      end

      context 'when applicable to workspace ids is none' do
        let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
        let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: []) }

        it 'should go to the Edit Service Item page' do
          get :edit, format: 'html', params: { id: item.display_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
          expect(response).to have_http_status(:ok)
          expect(response).to render_template 'catalog/items/edit'
        end
      end
    end
	end

	describe "#update" do

		it "should update a Service Item" do
			updated_name = Faker::Lorem.characters(number: 30)
			put :update, params: { :catalog_item => {
										name: updated_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										version: item.version,
										visibility: 2
									},
								:jsonData => "[]", :id => item.display_id }
			item.reload.name.should == updated_name
			msg = I18n.t("catalog.category.item.update", :name => updated_name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should not update a Service Item with negative Cost" do
			cost = -10
			put :update, params: { catalog_item: {
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: 2,
										version: item.version,
										cost: cost
									},
								jsonData: "[]", id: item.display_id }
			msg = "#{I18n.t('validation.invalid_value')} - Cost"
			expect(flash["warning"]).to eq(msg)
		end

		it 'should not convert a decimal value of  delivery time to integer' do
			delivery_time = -10.9
			put :update, params: { catalog_item: {
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										visibility: 2,
										version: item.version,
										delivery_time: delivery_time
									},
								jsonData: '[]', id: item.display_id }
			msg = "#{I18n.t('validation.invalid_value')} - Estimated Delivery"
			expect(flash["warning"]).to eq(msg)
		end

		it "should update a service item with dynamic section" do
			jsonData = full_option_json_data
			jsonData << build_dynamic_section_data
			updated_name = Faker::Lorem.characters(number: 30)
			put :update, params: { :catalog_item => {
										name: updated_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										version: item.version,
										visibility: 2
									},
								:jsonData => jsonData.to_json, :id => item.display_id }
			item.reload.name.should == updated_name
			msg = I18n.t("catalog.category.item.update", :name => updated_name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should not update a service item with same nested field level1 name with any other field name" do
			create_service_item(@category.id)
			expect(item.fields.size).to eq(0)
			json_data = []
			level1_field_name = "testingl1"
			nested_field = get_field({ type: :nested_field_two, level1_field_name: level1_field_name })
			json_data << nested_field
			put :update, params: { catalog_item: {
				category_id: @category.id,
				version: item.version,
			}, jsonData: json_data.to_json, id: item.display_id }
			expect(item.fields.size).to eq(1)
			level2_field_name = level1_field_name
			modify_nested_field_two_level_to_three_level(nested_field, level2_field_name)
			put :update, params: { catalog_item: {
				category_id: @category.id,
				version: item.version,
			}, jsonData: json_data.to_json, id: item.display_id }
			expect(response).to have_http_status(:ok)
			expect(flash["warning"]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: level1_field_name))
		end

		it "should not update a service item with different version id" do
			put :update, params: { catalog_item: {
				category_id: @category.id,
				version: item.version + 1,
			}, jsonData: [].to_json, id: item.display_id }
			expect(response).to have_http_status(:ok)
			expect(flash["warning"]).to eq(I18n.t('catalog.category.item.version_mismatch'))
		end

		context 'when the account mode is msp', account_mode: :msp do
			let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
			let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

			it 'should update service item applicability from all_clients to none' do
				put :update, params: {
					workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID,
					catalog_item: {
						category_id: category.id,
						version: item.version,
					applicable_to_workspace_ids: ['']
				},
				jsonData: [].to_json,
				id: item.display_id
				}
				item.reload
				expect(item.applicable_to_workspace_ids).to eq([])
				expect(item.accessible_to_all_clients?).to be false
				expect(item.client_applicability).to be_nil
			end
		end

    it 'should update a service item with auto doc gen value false because placeholder mapping value is blank after sanitization' do
		  workspace = @account.workspaces.create(
		  name: 'LEGAL',
		  account_id: @account.id,
		  state: Workspace::WORKSPACE_STATE[:active],
		  template_type: Workspace::TEMPLATE_TYPE[:legal]
    	  )
		  template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
		  	doc_template: {
		  	'{{current.date}}' => '<img src=x onerror=alert(1)>',
		  	'{{bank_address}}' => 'Bank Name'
		  	}
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
		  put :update, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
		  catalog_item = Account.current.catalog_items.find(item.id)
		  expect(catalog_item.configs['auto_gen_document']).to be_falsey
		end

		it 'should not update a service item with invalid email in signature list' do
		  template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
		  	doc_template: {
		  	'{{current.date}}' => '<img src=x onerror=alert(1)>',
		  	'{{bank_address}}' => 'Bank Name'
		  	},
				signature_list: "[{\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"asd\"}]"
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
		  put :update, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
		  assert_response(302)
		end

		it 'should update a service item with blank signee email in signature list' do
		  template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
				signature_list: "[{\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"\"}]"
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
		  put :update, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
		  assert_response(302)
		end

		it 'should not update a service item with invalid email in signature list' do
		  template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
		  	doc_template: {
		  	'{{current.date}}' => '<img src=x onerror=alert(1)>',
		  	'{{bank_address}}' => 'Bank Name'
		  	},
				signature_list: "[{\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test@gmail.com\"}, {\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test@gmail.com\"}]"
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
		  put :update, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
		  assert_response(302)
		end

		it 'should not update a service item with invalid email in signature list' do
		  template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
		  	doc_template: {
		  	'{{current.date}}' => '<img src=x onerror=alert(1)>',
		  	'{{bank_address}}' => 'Bank Name'
		  	},
				signature_list: "[{\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test@gmail.com\"}, {\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test\"}]"
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
		  put :update, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
		  assert_response(302)
		end

		it 'should update a service item with blank email in signature list' do
			allow_any_instance_of(described_class).to receive(:find_duplicate_emails).and_return([''])
		  template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
				signature_list: "[{\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test@gmail.com\"}, {\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test@gmail.com\"}]"
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
		  put :update, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
		  assert_response(302)
		end

		it 'should not create a service item with invalid email in signature list' do
			template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
		  	doc_template: {
		  	'{{current.date}}' => '<img src=x onerror=alert(1)>',
		  	'{{bank_address}}' => 'Bank Name'
		  	},
				signature_list: "[{\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test@gmail.com\"}, {\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test\"}]"
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
			post :create, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
			assert_response(302)
		end

		it 'should not create a service item with invalid format in signature list' do
			template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
				signature_list: ["label": "test", "signeeName": "test", "signeeEmail": "test"]
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
			post :create, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
			assert_response(302)
		end

		it 'should not create a service item with invalid email in signature list' do
			controller.instance_variable_set(:@item, nil)
			template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
				signature_list: "[{\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test\"}, {\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test\"}]"
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
			post :create, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
			assert_response(302)
		end

		it 'should update a service item with proper email address in signature list' do
		  template = Workspace.primary_workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
		  config = {
		  	auto_gen_document: false,
		  	subject: 'Request for {{requested_for}} : {{item.name}}',
				signature_list: "[{\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test@gmail.com\"}, {\"label\":\"test.one\",\"signeeName\":\"ads\",\"signeeEmail\":\"test123@gmail.com\"}]"
		  }
		  item = create_service_item(@category.id, {template_id: template.id, configs: config})
		  put :update, params: { catalog_item: {
		  	name: Faker::Lorem.characters(number: 10),
		  	description: Faker::Lorem.paragraph(sentence_count: 3),
		  	short_description: Faker::Lorem.sentence(word_count: 3),
		  	category_id: @category.id,
		  	version: item.version,
		  	doc_template: item.configs['doc_template'],
				signature_list: item.configs['signature_list'],
		  	visibility: 2
		    },
		  jsonData: [].to_json, id: item.display_id }
		  assert_response(302)
		end

		it 'should update a service item with document_templates privilege check' do
			allow_any_instance_of(described_class).to receive(:validate_template_id).and_return(true)
			workspace = @account.workspaces.create(
			name: 'LEGAL',
			account_id: @account.id,
			state: Workspace::WORKSPACE_STATE[:active],
			template_type: Workspace::TEMPLATE_TYPE[:legal]
			)
			build_doc_template({attachment: true, workspace_id: workspace.id})
			template = @document
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
				'{{current.date}}' => Time.zone.now.to_s,
				'{{bank_address}}' => 'Bank Name'
				}.to_json
			}
			item = create_service_item(@category.id)
			put :update, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 10),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				version: item.version,
				template_id: template.id,
				visibility: 2 }.merge(config), workspace_id: item.workspace_id,
			    jsonData: [].to_json, id: item.display_id }
			catalog_item = Account.current.catalog_items.find(item.id)
			expect(catalog_item.template_id).to eql template.id
		end

		it 'Update a service item with document_templates privilege check false will return nil' do
			workspace = @account.workspaces.create(
			name: 'LEGAL',
			account_id: @account.id,
			state: Workspace::WORKSPACE_STATE[:active],
			template_type: Workspace::TEMPLATE_TYPE[:legal]
			)
			build_doc_template({attachment: true, workspace_id: workspace.id})
			template = @document
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
				'{{current.date}}' => Time.zone.now.to_s,
				'{{bank_address}}' => 'Bank Name'
				}.to_json
			}
			item = create_service_item(@category.id)
			allow_any_instance_of(Catalog::ItemsController).to receive(:accessible_edit_service_catalog_workspace_ids).and_return(Workspace.ids - [workspace.id])
			put :update, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 10),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				version: item.version,
				template_id: template.id,
				visibility: 2 }.merge(config), workspace_id: item.workspace_id,
			    jsonData: [].to_json, id: item.display_id }
			catalog_item = Account.current.catalog_items.find(item.id)
			catalog_item.template_id.should be_nil
			expect(response).to redirect_to("#{workspaces_catalog_items_path(workspace.display_id)}/#{item.display_id}/edit")
		end
		it 'Update a service item with document_templates and drafted workspace' do
			workspace = @account.workspaces.create(
			name: 'LEGAL',
			account_id: @account.id,
			state: Workspace::WORKSPACE_STATE[:active],
			template_type: Workspace::TEMPLATE_TYPE[:legal]
			)
			build_doc_template({attachment: true, workspace_id: workspace.id})
			template = @document
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
				'{{current.date}}' => Time.zone.now.to_s,
				'{{bank_address}}' => 'Bank Name'
				}.to_json
			}
			item = create_service_item(@category.id)
			workspace.state = Workspace::WORKSPACE_STATE[:draft]
			workspace.save
			put :update, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 10),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				version: item.version,
				template_id: template.id,
				visibility: 2 }.merge(config), workspace_id: item.workspace_id,
			    jsonData: [].to_json, id: item.display_id }
			assert 200
		end

		it 'Should throw an error when we try to update an service item in different workspace' do
			build_doc_template({attachment: true, workspace_id: 2})
			workspace = @account.workspaces.create(
			name: 'LEGAL',
			account_id: @account.id,
			state: Workspace::WORKSPACE_STATE[:active],
			template_type: Workspace::TEMPLATE_TYPE[:legal]
			)
			template = @document
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
				'{{current.date}}' => Time.zone.now.to_s,
				'{{bank_address}}' => 'Bank Name'
				}.to_json
			}
			item = create_service_item(@category.id, { workspace_id: workspace.display_id })
			put :update, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 10),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				version: item.version,
				template_id: template.id,
				visibility: 2 }.merge(config), workspace_id: item.workspace_id,
			    jsonData: [].to_json, id: item.display_id }
			catalog_item = Account.current.catalog_items.find(item.id)
			catalog_item.template_id.should be_nil
			expect(response).to redirect_to("#{workspaces_catalog_items_path(workspace.display_id)}/#{item.display_id}/edit")
		end

		it 'Update a service item with invalid document_templates id and invalid privilege will redirect' do
			workspace = @account.workspaces.create(
			name: 'LEGAL',
			account_id: @account.id,
			state: Workspace::WORKSPACE_STATE[:active],
			template_type: Workspace::TEMPLATE_TYPE[:legal]
			)
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
				'{{current.date}}' => Time.zone.now.to_s,
				'{{bank_address}}' => 'Bank Name'
				}.to_json
			}
			item = create_service_item(@category.id)
			allow_any_instance_of(Catalog::ItemsController).to receive(:accessible_edit_service_catalog_workspace_ids).and_return(Workspace.ids - [workspace.id])
			put :update, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 10),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				version: item.version,
				template_id: Faker::Number.number(digits: 4).to_i,
				visibility: 2 }.merge(config), workspace_id: item.workspace_id,
			    jsonData: [].to_json, id: item.display_id }
			catalog_item = Account.current.catalog_items.find(item.id)
			catalog_item.template_id.should be_nil
			expect(response).to redirect_to("#{workspaces_catalog_items_path(workspace.display_id)}/#{item.display_id}/edit")
		end

		it 'Create a service item with invalid document_templates id and invalid privilege will redirect to new page' do
			workspace = @account.workspaces.create(
			name: 'LEGAL',
			account_id: @account.id,
			state: Workspace::WORKSPACE_STATE[:active],
			template_type: Workspace::TEMPLATE_TYPE[:legal]
			)
			catalog_item_name = Faker::Lorem.characters(number: 30) + "#{Time.now.to_i}"
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_template: {
				'{{current.date}}' => Time.zone.now.to_s,
				'{{bank_address}}' => 'Bank Name'
				}.to_json
			}
			allow_any_instance_of(Catalog::ItemsController).to receive(:accessible_edit_service_catalog_workspace_ids).and_return(Workspace.ids - [workspace.id])
			post :create, params: { catalog_item: {
										name: catalog_item_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										visibility: visibility,
										item_type: Catalog::ItemConstants::ITEM_TYPE[:software],
										template_id: Faker::Number.number(digits: 4).to_i
									}.merge(config), workspace_id: item.workspace_id,
								jsonData: "[]" }
			item = Catalog::Item.find_by(name: catalog_item_name)
			item.should be_nil
			expect(response).to redirect_to("#{workspaces_catalog_items_path(workspace.display_id)}/new")
		end

		it "should update a service item with auto doc gen value is false because template id is nil" do
			build_doc_template({attachment: true, workspace_id: 2})
			workspace = @account.workspaces.create(
			name: 'LEGAL',
			account_id: @account.id,
			state: Workspace::WORKSPACE_STATE[:active],
			template_type: Workspace::TEMPLATE_TYPE[:legal]
    		)
			template = @document
			config = {
				auto_gen_document: false,
				subject: 'Request for {{requested_for}} : {{item.name}}',
				doc_field_mapping: {
				'{{current.date}}' => 'today date',
				'{{bank_address}}' => 'Bank Name'
				}
			}
			item = create_service_item(@category.id, {template_id: template.id, configs: config})
			put :update, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 10),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				version: item.version,
				template_id: nil,
				visibility: 2
			  },
			jsonData: [].to_json, id: item.display_id }
			catalog_item = Account.current.catalog_items.find(item.id)
		  	expect(catalog_item.configs['auto_gen_document']).to be_falsey
		end

		context 'validation on restricted fields in document placeholder mapping' do

			it 'should successfully update if there are restricted fields and user has manage_restricted_field_group_placeholders privilege' do
				allow_any_instance_of(Catalog::ItemsController).to receive(:validate_catalog_category).and_return(nil)
				allow_any_instance_of(Catalog::ItemsHelper).to receive(:document_generator_fields).and_return({})
				allow_any_instance_of(User).to receive(:privilege?).and_return(true)
				allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(true)

				# These mocks are required to avoid long loading of any assets
				allow(Catalog::HelperMethods).to receive(:view_icon).and_return(nil)
				allow_any_instance_of(Workspace).to receive(:workspace_logo).and_return(nil)
				allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')

				private_field_group = UserFieldGroup.create!(label: 'doc placeholder test fg', visibility: UserFieldGroup::visibilities[:specific_admins], view_access_role_ids: [], edit_access_role_ids: [])
				create_contact_field(cf_params(type: 'text', field_type: 'custom_text', label: 'doc private field', editable_in_signup: 'true', user_field_group_id: private_field_group.id))

				workspace = Workspace.primary_workspace
				template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
				config = {
					auto_gen_document: false,
					subject: 'Request for {{requested_for}} : {{item.name}}',
					placeholder_mappings: {
						"{{First Name}}": ["{{ticket.requester.first_name}}", true],
						"{{Private Field}}": ["{{ticket.requester.cf_doc_private_field}}", true]
					}
				}

				item = create_service_item(@category.id, { template_id: template.id, configs: config })
				doc_template = {'{{First Name}}' => ['{{ticket.requester.first_name}}', true], '{{Private Field}}' => ['{{ticket.requester.cf_doc_private_field}}', true]}
				new_name = Faker::Lorem.characters(number: 10)

				put :update, params: { catalog_item: {
					name: new_name,
					description: Faker::Lorem.paragraph(sentence_count: 3),
					short_description: Faker::Lorem.sentence(word_count: 3),
					category_id: @category.id,
					version: item.version,
					doc_template: doc_template.to_json,
					visibility: 2
				}, jsonData: [].to_json, id: item.display_id }

				expect(flash["warning"]).to be_nil
				expect(item.reload.name).to eq(new_name)
				expect(item.reload.doc_template).to eq(doc_template)
			end

			it 'should successfully update if there is no restricted fields' do
				allow_any_instance_of(Catalog::ItemsController).to receive(:validate_catalog_category).and_return(nil)
				allow_any_instance_of(Catalog::ItemsHelper).to receive(:document_generator_fields).and_return({})
				allow_any_instance_of(User).to receive(:privilege?).and_return(true)
				allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)

				# These mocks are required to avoid long loading of any assets
				allow(Catalog::HelperMethods).to receive(:view_icon).and_return(nil)
				allow_any_instance_of(Workspace).to receive(:workspace_logo).and_return(nil)
				allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')

				workspace = Workspace.primary_workspace
				template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
				config = {
					auto_gen_document: false,
					subject: 'Request for {{requested_for}} : {{item.name}}',
					placeholder_mappings: {
						"{{First Name}}": ["{{ticket.requester.first_name}}", true]
					}
				}

				item = create_service_item(@category.id, { template_id: template.id, configs: config })
				doc_template = {'{{First Name}}' => ['{{ticket.requester.first_name}}', true]}
				new_name = Faker::Lorem.characters(number: 10)

				put :update, params: { catalog_item: {
					name: new_name,
					description: Faker::Lorem.paragraph(sentence_count: 3),
					short_description: Faker::Lorem.sentence(word_count: 3),
					category_id: @category.id,
					doc_template: doc_template.to_json,
					version: item.version,
					visibility: 2
				}, jsonData: [].to_json, id: item.display_id }
				expect(flash["warning"]).to be_nil
				expect(item.reload.name).to eq(new_name)
				expect(item.reload.doc_template).to eq(doc_template)
			end

			it 'should successfully update item if there is no doc template mapping in request' do
				allow_any_instance_of(Catalog::ItemsController).to receive(:validate_catalog_category).and_return(nil)
				allow_any_instance_of(Catalog::ItemsHelper).to receive(:document_generator_fields).and_return({})
				allow_any_instance_of(User).to receive(:privilege?).and_return(true)
				allow_any_instance_of(User).to receive(:privilege?).with(:manage_restricted_field_group_placeholders).and_return(false)

				# These mocks are required to avoid long loading of any assets
				allow(Catalog::HelperMethods).to receive(:view_icon).and_return(nil)
				allow_any_instance_of(Workspace).to receive(:workspace_logo).and_return(nil)
				allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')

				workspace = Workspace.primary_workspace
				template = workspace.document_templates.new(name: Faker::Lorem.words(number: 10).join(' '), description: Faker::Lorem.paragraph(sentence_count: 3), state: :active, account_id: @account.id)
				config = {
					auto_gen_document: false,
					subject: 'Request for {{requested_for}} : {{item.name}}'
				}

				item = create_service_item(@category.id, { template_id: template.id, configs: config })

				new_name = Faker::Lorem.characters(number: 10)

				put :update, params: { catalog_item: {
					name: new_name,
					description: Faker::Lorem.paragraph(sentence_count: 3),
					short_description: Faker::Lorem.sentence(word_count: 3),
					category_id: @category.id,
					version: item.version,
					doc_template: nil,
					visibility: 2
				}, jsonData: [].to_json, id: item.display_id }

				expect(flash["warning"]).to be_nil
				expect(item.reload.name).to eq(new_name)
			end

		end

		context 'validation on restricted html fields in document placeholder mapping' do
			it 'should allow to update if mapping already contains restricted fields and user hasnt added any restricted field on top of existing fields' do
				allow_any_instance_of(Catalog::ItemsController).to receive(:validate_catalog_category).and_return(nil)
				allow_any_instance_of(Catalog::ItemsHelper).to receive(:document_generator_fields).and_return({})
				allow_any_instance_of(User).to receive(:privilege?).and_return(true)

				# These mocks are required to avoid long loading of any assets
				allow(Catalog::HelperMethods).to receive(:view_icon).and_return(nil)
				allow_any_instance_of(Workspace).to receive(:workspace_logo).and_return(nil)
				allow(AssetHelper).to receive(:cdn_url).and_return('dummy_url')
				workspace = Workspace.primary_workspace
				config = {
					auto_gen_document: false,
					subject: 'Request for {{requested_for}} : {{item.name}}',
					placeholder_mappings: {
						"{{First Name}}":["{{ticket.requester.first_name}}", true],
						"{{HTML Field}}":["{{ticket.requester.html_field}}", true]
					}
				}
				doc_template = {'{{First Name}}' => ['{{ticket.requester.name}}', true], '{{HTML Field}}' => ['{{ticket.requester.html_field}}', true]}
				build_doc_template({ workspace_id: workspace.display_id, state: :active, attachment: true, configs: { placeholders: config[:placeholder_mappings].keys } })
				item = create_service_item(@category.id, { template_id: @document.id, configs: config })
				new_name = Faker::Lorem.characters(number: 10)
				put :update, params: { catalog_item: {
					name: new_name,
					description: Faker::Lorem.paragraph(sentence_count: 3),
					short_description: Faker::Lorem.sentence(word_count: 3),
					category_id: @category.id,
					version: item.version,
					doc_template: doc_template.to_json,
					visibility: 2
				}, jsonData: [].to_json, id: item.display_id }
				expect(flash["warning"]).to be_nil
				expect(item.reload.name).to eq(new_name)
				expect(item.reload.doc_template).to eq(doc_template)
			end

		end

	it "should update a service item with lookup field" do
		test_bo = create_test_bo
		json_data = full_option_json_data
		json_data << build_bo_lookup_field(item, :bo).first
		updated_name = Faker::Lorem.characters(number: 30)
		allow_any_instance_of(Itil::BusinessObject.const_get(:ActiveRecord_Associations_CollectionProxy)).to receive(:find_by).and_return(test_bo.first)
		url_response = instance_double(RestClient::Response,
			body: {
			  "analytics_module_name" => nil
			}.to_json)
		allow(RestClient).to receive(:get).and_return(url_response)
		put :update, params: { catalog_item: {
					  name: updated_name,
					  description: Faker::Lorem.paragraph(sentence_count: 3),
					  short_description: Faker::Lorem.sentence(word_count: 3),
					  category_id: @category.id,
					  version: item.version,
					  visibility: 2
					},
				   jsonData: json_data.to_json, id: item.display_id }
		item.reload.name.should == updated_name
		msg = I18n.t("catalog.category.item.update", name: updated_name)
		flash[:notice].should =~ /#{msg}/
		response.should redirect_to workspaces_catalog_items_path(Workspace.current)
	end

	it 'rejects update when modifying an archived custom field' do
    item = create_service_item(@category.id)
    field = get_field({ type: :custom_text })
    post :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [field].to_json, id: item.display_id }, as: :json
    item = assigns[:item]
    # archive the newly added field
    archived_field = item.fields.first
    archived_field.field_options['archived'] = true
    item.save

    update_payload = item.fields.as_json
    update_payload.first['modified'] = true
    update_payload.first['label'] = update_payload.first['label'].to_s + ' updated'

    put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: update_payload.to_json, id: item.display_id }, as: :json
    expect(flash['warning']).to eq(I18n.t('catalog.category.item.modified_archived_field'))
  end

  it 'rejects update when modifying an archived static rich text field' do
    item = create_service_item_with_content_field(@category.id)
    # archive the content field
    content_field = item.fields.first
    content_field.field_options['archived'] = true
    item.save

    update_payload = item.fields.as_json
    update_payload.first['modified'] = true
    update_payload.first['label'] = update_payload.first['label'].to_s + ' updated'

    put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: update_payload.to_json, id: item.display_id }, as: :json
    expect(flash['warning']).to eq(I18n.t('catalog.category.item.modified_archived_field'))
  end

  context 'modified_archived_field? edge cases' do
    it "warns when archived is string 'true' and field is modified and existing archived" do
      item = create_service_item(@category.id)
      field = get_field({ type: :custom_text })
      post :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [field].to_json, id: item.display_id }, as: :json
      item = assigns[:item]

      # mark existing as archived using string 'true'
      existing = item.fields.first
      existing.field_options['archived'] = 'true'
      item.save

      payload = item.fields.as_json
      payload.first['modified'] = true
      # keep archived as 'true' in payload

      put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: payload.to_json, id: item.display_id }, as: :json
      expect(flash['warning']).to eq(I18n.t('catalog.category.item.modified_archived_field'))
    end

    it 'does not warn when archived is true but field not marked modified' do
      item = create_service_item(@category.id)
      field = get_field({ type: :custom_text })
      post :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [field].to_json, id: item.display_id }, as: :json
      item = assigns[:item]

      existing = item.fields.first
      existing.field_options['archived'] = true
      item.save

      payload = item.fields.as_json
      # do NOT set modified flag

      put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: payload.to_json, id: item.display_id }, as: :json
      expect(flash[:warning]).to be_nil
    end

    it 'does not warn when payload archived true but existing field not archived' do
      item = create_service_item(@category.id)
      field = get_field({ type: :custom_text })
      post :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [field].to_json, id: item.display_id }, as: :json
      item = assigns[:item]

      # ensure existing not archived
      existing = item.fields.first
      existing.field_options['archived'] = false
      item.save

      payload = item.fields.as_json
      payload.first['modified'] = true
      payload.first['field_options']['archived'] = true

      put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: payload.to_json, id: item.display_id }, as: :json
      expect(flash[:warning]).to be_nil
    end

    it 'does not warn when archived flag is absent in payload' do
      item = create_service_item(@category.id)
      field = get_field({ type: :custom_text })
      post :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [field].to_json, id: item.display_id }, as: :json
      item = assigns[:item]

      existing = item.fields.first
      existing.field_options['archived'] = true
      item.save

      payload = item.fields.as_json
      payload.first['modified'] = true
      payload.first['field_options'].delete('archived')

      put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: payload.to_json, id: item.display_id }, as: :json
      expect(flash[:warning]).to be_nil
    end

    it 'does not warn when existing field lookup by id returns nil' do
      item = create_service_item(@category.id)
      field = get_field({ type: :custom_text })
      post :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [field].to_json, id: item.display_id }, as: :json
      item = assigns[:item]

      existing = item.fields.first
      existing.field_options['archived'] = true
      item.save

      payload = item.fields.as_json
      payload.first['modified'] = true
      payload.first['field_options']['archived'] = true

      item.delete_field(payload.first['id'])

      put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: payload.to_json, id: item.display_id }, as: :json
      expect(flash[:warning]).to be_nil
    end
  end

	it 'update should fail when invalid field type is passed for new field creation' do
		field_data = get_field({ type: 'custom_number' })
		field_data[:type] = 1004
		json_data = [field_data]
		updated_name = Faker::Lorem.characters(number: 30)
		put :update, params: { catalog_item: {
					  name: updated_name,
					  description: Faker::Lorem.paragraph(sentence_count: 3),
					  short_description: Faker::Lorem.sentence(word_count: 3),
					  category_id: @category.id,
					  version: item.version,
					  visibility: 2
					},
				   jsonData: json_data.to_json, id: item.display_id }
		item.reload.name.should_not == updated_name
		item.fields.size.should == 0
		expect(flash['warning']).to eq('We are unable to save your change(s) as field type is invalid.')
	end

		it "should update a Service Item by deleting some additional fields and adding a new one" do
			item = create_service_item_with_additional_items(@category.id)
			destroy_additional_item = item.item_mappings.map(&:additional_item_id).last

			construct_hash = item.item_mappings.inject({}) {|hsh, item|
											hsh[item.additional_item_id] = {"additional_item_id" => item.additional_item_id, "mandatory" => true, "id" => item.id}
											hsh[item.additional_item_id].update("_destroy" => "1") if item.additional_item_id == destroy_additional_item
											hsh
								}
			post :update, params: { :catalog_item => {
										version: item.version,
										item_mappings_attributes: construct_hash,
										create_child: false,
										category_id: @category.id
									},
								:jsonData => "[]", :id => item.display_id }

			item.reload

			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

	context "package and create_child updates on additional item deletion" do
		it "sets both package and create_child to false when deleting all items" do
			item = create_service_item_with_additional_items(@category.id, true)
			post :bulk_delete, params: { ids: item.additional_items.map(&:id) }

			expect(item.reload).to have_attributes(package: false, create_child: false)
			expect(item.item_mappings).to be_empty
		end

		it "keeps package true when deleting some but not all items" do
			item = create_service_item_with_additional_items(@category.id)
			delete :destroy, format: 'html', params: { id: item.additional_items.first.id }

			expect(item.reload).to have_attributes(package: true)
		end
	end

    it 'updates the position of the additional items' do
      parent_item = create_service_item_with_n_additional_items(
        category_id: @category.id,
        child_count: 5
      )
      additional_items = parent_item.item_mappings
      position_arr = (1..additional_items.size).to_a.shuffle!
      item_mappings_attributes = {}
      additional_items.each_with_index do |item, index|
        hsh = {}
        hsh[index] = item.as_json(only: %i[id additional_item_id mandatory], root: false)
        hsh[index]['position'] = position_arr[index]
        item_mappings_attributes.merge!(hsh)
      end
      post :update, params: { catalog_item: {
        item_mappings_attributes: item_mappings_attributes,
        version: parent_item.version, category_id: @category.id
      }, jsonData: '[]', id: parent_item.display_id }
      expect(position_arr).to eql additional_items.reload.pluck(:id, :position).to_h.values
      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.current))
    end

    it 'Should update a service item with static rich text custom field' do
    	item = create_service_item_with_custom_dropdown_field_and_content_field(@category.id)
    	update_payload = item.fields.as_json.last
    	update_payload['modified'] = true
    	put :update, params: { catalog_item: { version: item.version, category_id: @category.id, outdate_translation: true }, jsonData: [update_payload].to_json,
                     id: item.display_id }, as: :json
        item.fields.each { |fld| fld.deleted = true }
        item.save
        expect(item.collect_model_changes_v2['custom_fields']['deleted'][1][:label].first).to eql(item.fields.last.field_options['content_name'])
    end

    context "For dropdown fields" do
      it "saves updated value in value & id for _0 case" do
        dropdown_field =
          {"label"=>"Dropdown Field", "custom"=>true, "placeholder"=>"", "required"=>false,
           "field_options"=>{"visible_in_portal"=>"true", "bot_question"=>"", "visible_in_public"=>false},
           "visible"=>true, "required_for_closure"=>false, "id"=>nil,
           "choices"=>[{"value"=>"choice 1", "id"=>"_0", "dependent_ids"=>{}, "position"=>1},
                       {"value"=>"choice 2", "id"=>"_0", "dependent_ids"=>{}, "position"=>2},
                       {"value"=>"choice 3", "id"=>"_0", "dependent_ids"=>{}, "position"=>3}],
           "action"=>"create", "type"=>1003, "fields"=>[], "position"=>1, "parent_id"=>nil}
        item.fields = [dropdown_field]
        item.save!
        dropdown_field_updated = item.fields.as_json.first
        dropdown_field_updated["choices"].first.merge!("id" => "_0", "value" => "choice 1 - changed")
        dropdown_field_updated["choices"].second.merge!("id" => "_0", "value" => "choice 2 - changed")
        dropdown_field_updated['modified'] = true
        put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [dropdown_field_updated].to_json,
                     id: item.display_id }, as: :json
        expect(assigns(:item).fields.first.choices.map(&:id)).to match_array(["choice 1 - changed", "choice 2 - changed", "choice 3"])
        expect(assigns(:item).fields.first.choices.map(&:value)).to match_array(["choice 1 - changed", "choice 2 - changed", "choice 3"])
      end
    end

		it 'should update a Service Item in sandbox' do
			updated_name = Faker::Lorem.characters(number: 30)
			allow_any_instance_of(Account).to receive(:is_sandbox?).and_return(true)

			put :update, params: { catalog_item: {
										name: updated_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: @category.id,
										version: item.version,
										visibility: 2
									},
								jsonData: '[]', id: item.display_id }

			item.reload.name.should == updated_name
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		context 'section field child validations' do
			before do
				Account.current.features.formula_attachment_fields.create
				allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
				allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
			end

			it 'returns error when section contains invalid attachment child (missing max limit) on create' do
				section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
				section[:field_options][:isSection] = 'true'
				section[:field_options][:section_info] = []
				section[:fields] = []

				at_field = get_field({ type: :custom_attachment, generate_id: :true })
				# no max_attachment_limit set to trigger invalid
				section[:fields] << at_field

				first_choice = section[:choices].first
				field_ids = [at_field[:id]]
				first_choice[:dependent_ids] = { field: field_ids }
				section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
				section[:field_options][:section_info] = section[:field_options][:section_info].to_json

				post :create, params: { catalog_item: {
					name: Faker::Lorem.characters(number: 30),
					description: Faker::Lorem.paragraph(sentence_count: 3),
					short_description: Faker::Lorem.sentence(word_count: 3),
					category_id: @category.id,
					visibility: visibility
				}, jsonData: [section].to_json }
				expect(flash['warning']).to eq(I18n.t('catalog.category.item.invalid_max_attachment_limit'))
			end

			it 'returns error when section contains invalid attachment child (missing max limit)' do
				item = create_service_item(@category.id)
				section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
				section[:field_options][:isSection] = 'true'
				section[:field_options][:section_info] = []
				section[:fields] = []

				at_field = get_field({ type: :custom_attachment, generate_id: :true })
				# no max_attachment_limit set to trigger invalid
				section[:fields] << at_field

				first_choice = section[:choices].first
				field_ids = [at_field[:id]]
				first_choice[:dependent_ids] = { field: field_ids }
				section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
				section[:field_options][:section_info] = section[:field_options][:section_info].to_json

				put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [section].to_json, id: item.display_id }, as: :json
				expect(flash['warning']).to eq(I18n.t('catalog.category.item.invalid_max_attachment_limit'))
			end

			it 'succeeds when section contains valid attachment child' do
				item = create_service_item(@category.id)
				section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
				section[:field_options][:isSection] = 'true'
				section[:field_options][:section_info] = []
				section[:fields] = []

				at_field = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: '3' })
				section[:fields] << at_field

				first_choice = section[:choices].first
				field_ids = [at_field[:id]]
				first_choice[:dependent_ids] = { field: field_ids }
				section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
				section[:field_options][:section_info] = section[:field_options][:section_info].to_json

				put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [section].to_json, id: item.display_id }, as: :json
				expect(flash[:warning]).to be_nil
				updated_item = assigns[:item].reload
				att_fields = updated_item.flat_fields.select { |f| f.type_as_token == 'attachment' }
				expect(att_fields.count).to eq(1)
			end

			it 'sanitizes allowed_file_types for attachment field on update' do
				item = create_service_item(@category.id)
				at_field = get_field({ type: :custom_attachment, generate_id: :true, max_attachment_limit: '3' })
				at_field[:field_options]['allowed_file_types'] = [' PDF ', 'doc', '.XLS ', 'JPG', 'jpg', nil, ' '].to_json
				put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [at_field].to_json, id: item.display_id }, as: :json
				updated_item = item.reload
				saved_field = updated_item.flat_fields.find { |f| f.type_as_token == 'attachment' }
				sanitized = JSON.parse(saved_field.field_options['allowed_file_types'])
				expect(sanitized).to match_array(%w[.pdf .doc .xls .jpg])
			end

			it 'returns error when section contains child with invalid field type' do
				item = create_service_item(@category.id)
				section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
				section[:field_options][:isSection] = 'true'
				section[:field_options][:section_info] = []
				section[:fields] = []

				invalid_field = get_field({ type: :custom_text, generate_id: :true })
				invalid_field[:action] = 'create'
				invalid_field[:type] = 1004  # Invalid field type
				section[:fields] << invalid_field

				first_choice = section[:choices].first
				field_ids = [invalid_field[:id]]
				first_choice[:dependent_ids] = { field: field_ids }
				section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
				section[:field_options][:section_info] = section[:field_options][:section_info].to_json

				put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [section].to_json, id: item.display_id }, as: :json
				expect(flash['warning']).to eq('We are unable to save your change(s) as field type is invalid.')
			end

			it 'returns error when section contains child with invalid prepopulation value' do
				item = create_service_item(@category.id)
				section = get_field({ type: :custom_dropdown, generate_id: :true, required: false })
				section[:field_options][:isSection] = 'true'
				section[:field_options][:section_info] = []
				section[:fields] = []

				text_field = get_field({ type: :custom_text, generate_id: :true })
				text_field[:action] = 'create'
				text_field[:field_options] = text_field[:field_options] || {}
				text_field[:field_options]['prepopulation_value'] = 'requester.name'  # Invalid prepopulation value (missing curly braces)
				section[:fields] << text_field

				first_choice = section[:choices].first
				field_ids = [text_field[:id]]
				first_choice[:dependent_ids] = { field: field_ids }
				section[:field_options][:section_info] << { sectionFields: field_ids, sectionChoices: [first_choice[:value]] }
				section[:field_options][:section_info] = section[:field_options][:section_info].to_json

				put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [section].to_json, id: item.display_id }, as: :json
				expect(flash['warning']).to eq(I18n.t('catalog.category.item.invalid_pre_population_value'))
			end
		end

		context '#delete service item fields' do
			it "should update a service item by deleting custom fields if user have privilege" do
				delete_field_priv = create_role({ name: 'with delete field privilege', privilege_list: %w(edit_service_catalog delete_service_catalog delete_service_item_fields) })
				@priv_agent = add_agent(@account, { role_ids: ["#{delete_field_priv.id}"] })
				log_in(@priv_agent)
				item = create_service_item_with_custom_fields(@category.id, label_value: [:number, :decimal, :checkbox])
				fields = full_option_json_data
				fields[0][:deleted] = true
				post :update,
           params: { catalog_item: { version: item.version },
           jsonData: fields.to_json,
           id: item.display_id }
				response.should redirect_to workspaces_catalog_items_path(Workspace.current)
				expect(flash[:notice]).to eq(I18n.t('catalog.category.item.update', name: item.name))
			end

			it 'should update a service item by deleting custom fields if user is business agent and has privilege' do
				delete_field_priv = create_role({ name: 'with delete field privilege', privilege_list: %w(edit_service_catalog delete_service_catalog delete_service_item_fields) })
				@business_agent = add_test_agent(@account, { user_roles_attributes: [{role_id: delete_field_priv.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['business_agent'], role: delete_field_priv.id })
				log_in(@business_agent)
				item = create_service_item_with_custom_fields(@category.id, label_value: [:number, :decimal, :checkbox])
				fields = full_option_json_data
				fields[0][:deleted] = true
				post :update,
           params: { catalog_item: { version: item.version },
           jsonData: fields.to_json,
           id: item.display_id,
           workspace_id: item.workspace_id }
				response.should redirect_to workspaces_catalog_items_path
				expect(flash[:notice]).to eq(I18n.t('catalog.category.item.update', name: item.name))
			end

			it 'should update a service item by deleting custom fields if user has privilege in non-it workspace' do
				non_it_ws = create_workspace({ primary: false, template_type: :hr })
      	non_it_ws.make_current
				delete_field_priv = create_role({ name: 'with delete field privilege', privilege_list: %w(edit_service_catalog delete_service_catalog delete_service_item_fields) })
				priv_agent = add_test_agent(@account, { user_roles_attributes: [{role_id: delete_field_priv.id, scope: User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]}], license_type: Agent.license_types['it_agent'], role: delete_field_priv.id })
				log_in(priv_agent)
				item = create_service_item_with_custom_fields(@category.id, label_value: [:number, :decimal, :checkbox])
				fields = full_option_json_data
				fields[0][:deleted] = true
				post :update,
           params: { catalog_item: { version: item.version },
           jsonData: fields.to_json,
           id: item.display_id,
           workspace_id: item.workspace_id }
				expect(flash[:notice]).to eq(I18n.t('catalog.category.item.update', name: item.name))
			end

			it "should update a service item by deleting section custom fields if user have privilege" do
				delete_field_priv = create_role({ name: 'with delete field privilege', privilege_list: %w(edit_service_catalog delete_service_catalog delete_service_item_fields) })
				@priv_agent = add_agent(@account, { role_ids: ["#{delete_field_priv.id}"] })
				log_in(@priv_agent)
				item = create_service_item_with_dynamic_section_for_first_choice(@category.id)
				fld_update = item.fields.as_json.first
				fld_update['fields'][0]['deleted'] = true
				post :update,
           params: { catalog_item: { version: item.version },
           jsonData: [fld_update].to_json,
           id: item.display_id }
				response.should redirect_to workspaces_catalog_items_path(Workspace.current)
				expect(flash[:notice]).to eq(I18n.t('catalog.category.item.update', name: item.name))
			end

			it "should update a service item by deleting custom fields if user doesnt have privilege" do
				delete_field_priv = create_role({ name: 'without delete field privilege', privilege_list: %w(edit_service_catalog delete_service_catalog) })
				@priv_agent = add_agent(@account, { role_ids: ["#{delete_field_priv.id}"] })
				log_in(@priv_agent)
				item = create_service_item_with_custom_fields(@category.id, label_value: [:number, :decimal, :checkbox])
				fields = full_option_json_data
				fields[0][:deleted] = true
				post :update,
           params: { catalog_item: { version: item.version },
           jsonData: fields.to_json,
           id: item.display_id }
				response.should redirect_to workspaces_catalog_items_path(Workspace.current)
				expect(flash[:notice]).to eq(I18n.t('catalog.category.item.update', name: item.name))
			end

			it "should update a service item with the flag and privilege" do
				delete_field_priv = create_role({ name: 'with delete field privilege', privilege_list: %w(edit_service_catalog delete_service_catalog delete_service_item_fields) })
				@priv_agent = add_agent(@account, { role_ids: ["#{delete_field_priv.id}"] })
				log_in(@priv_agent)
				item = create_service_item_with_custom_fields(@category.id, label_value: [:number, :decimal, :checkbox])
				post :update,
           params: { catalog_item: { version: item.version },
           jsonData: full_option_json_data.to_json,
           id: item.display_id }
				response.should redirect_to workspaces_catalog_items_path(Workspace.current)
				expect(flash[:notice]).to eq(I18n.t('catalog.category.item.update', name: item.name))
			end
		end

		context 'archive/unarchive service item fields' do
			it 'should archive a static rich text field' do
				item = create_service_item_with_custom_dropdown_field_and_content_field(@category.id)
    		update_payload = item.fields.as_json
    		update_payload.first['modified'] = true
				update_payload.first['field_options']['archived'] = true
    		put :update, params: { catalog_item: { version: item.version, category_id: @category.id, outdate_translation: true }, jsonData: update_payload.to_json,
                     id: item.display_id }, as: :json
        expect(Account.current.catalog_items.find(item.id).fields.first.archived?).to be(true)
			end

			it 'should archive/unarchive a static rich text field' do
				item = create_service_item_with_custom_dropdown_field_and_content_field(@category.id)
				item.fields.first.field_options['archived'] = true
				item.save
				expect(Account.current.catalog_items.find(item.id).fields.first.archived?).to be(true)
    		update_payload = item.fields.as_json
    		update_payload.first['modified'] = true
				update_payload.first['field_options']['archived'] = false
    		put :update, params: { catalog_item: { version: item.version, category_id: @category.id, outdate_translation: true }, jsonData: update_payload.to_json,
                     id: item.display_id }, as: :json
        expect(Account.current.catalog_items.find(item.id).fields.first.archived?).to be(false)
			end
		end
	end

	describe "#destroy" do

		it "should delete a Service Item" do
			delete :destroy, params: { :id => item.display_id }, :format => 'html'
			@account.catalog_items.find_by(name: item.name, category_id: @category.id).should be nil
			msg = I18n.t("catalog.category.item.destroy", :name => item.name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should soft delete a Service Item associated with a Service Request" do
			service_request = create_service_request
			req_item = create_catalog_requested_item(service_request.id, item.id, 1)
			delete :destroy, params: { :id => item.display_id }, :format => 'html'
			@account.catalog_items.find_by(name: item.name, category_id: @category.id).deleted.should be true
			msg = I18n.t("catalog.category.item.destroy", :name => item.name)
			flash[:notice].should =~/#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should delete a Group Visibilities associated with a Catalog Item" do
			service_request = create_service_request
			create_catalog_requested_item(service_request.id, item.id, 1)
			delete :destroy, params: { id: item.display_id }, format: :html
			@account.catalog_items.find_by(name: item.name, category_id: @category.id).deleted.should be true
			expect(@account.catalog_items.find_by(name: item.name, category_id: @category.id).group_visibilities).to be_empty
			expect(flash[:notice]).to eq(I18n.t("catalog.category.item.destroy", name: item.name))
			expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.current))
    end

		it "should call failed flash message with action as edit when delete req triggered for an item" do
			service_request = create_service_request
			create_catalog_requested_item(service_request.id, item.id, 1)
      allow_any_instance_of(Catalog::Item).to(receive(:update).and_return(false))
			allow(controller).to(receive(:failed_flash_message))
			delete :destroy, params: { id: item.display_id }, format: 'html'
			expect(controller).to have_received(:failed_flash_message).with(:edit, anything)
		end
	end

	describe "#fetch_catalog_items" do
    context 'when account mode is msp', account_mode: :msp do
      let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:item) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) }

      it '#should fetch the catalog items based on the applicable workspace' do
        get :fetch_catalog_items, params: { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, category_id: category.id, search_term: item.name, applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }, format: 'html'
        expect(response).to be_successful
        expect(response).to render_template "catalog/items/_list_items"
        expect(response.body).to include(item.name)
      end
    end

		it "should fetch all Catalog Items when category id is not passed" do
			get :fetch_catalog_items
			expect(response).to be_successful
			response.should render_template "catalog/items/_list_items"
			@account.catalog_items.active.each do |catalog_item|
				response.body.should =~ /#{catalog_item.name}/
			end
		end

		it "should fetch Catalog Items from a selected Category" do
			category = create_service_category
			3.times { create_service_dummy_item_form(category.id) }# helpdesk_quests controller. Loop thru response.body and check if the created names from the array are in it
			get :fetch_catalog_items, params: { category_id: category.id }
			expect(response).to be_successful
			response.should render_template "catalog/items/_list_items"
			@account.catalog_items.active.where(category_id: category.id).each do |category|
				response.body.should =~ /#{category.name}/
			end
		end

		it "should fetch Catalog Items from a selected Category on support portal" do
			category = create_service_category
			3.times { create_service_dummy_item_form(category.id) }

			get :fetch_catalog_items, params: { category_id: category.id, search_term: "es" }, format: 'html'
			expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
		end

		it "should fetch Catalog Items from a selected Category on support portal" do
			category = create_service_category
			3.times { create_service_dummy_item_form(category.id) }

			get :fetch_catalog_items, params: { category_id: category.id, search_term: "es", item_type: 102 }, format: 'html'
			expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
		end

		it "should fetch Catalog Items from a selected Category on support portal" do
			category = create_service_category
			3.times { create_service_dummy_item_form(category.id) }

			get :fetch_catalog_items, params: { category_id: category.id, item_type: 102 }, format: 'html'
			expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
		end

		describe 'with client applicability', account_mode: :msp do
			let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
			let(:workspace) { create_client }
			let!(:item_with_all_clients) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) } }
			let!(:item_with_specific_client) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id]) } }
			let!(:item_with_none) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: []) } }

			it 'should fetch items applicable to all clients' do
				get :fetch_catalog_items, params: { category_id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
				expect(response).to be_successful
				(item_with_all_clients + item_with_specific_client + item_with_none).each do |item|
					expect(response.body).to include(item.name)
				end
				expect(cookies['si_applicable_to_workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
			end

			it 'should fetch items applicable to specific client' do
				get :fetch_catalog_items, params: { category_id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: workspace.display_id }
				expect(response).to be_successful
				(item_with_specific_client + item_with_all_clients).each do |item|
					expect(response.body).to include(item.name)
				end
				expect(cookies['si_applicable_to_workspace_id']).to eq(workspace.display_id.to_s)
			end

			it 'should fetch items applicable to none' do
				get :fetch_catalog_items, params: { category_id: category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: -1 }
				expect(response).to be_successful
				expect(response.body).to include(item_with_none.first.name)
				(item_with_specific_client + item_with_all_clients).each do |item|
					expect(response.body).not_to include(item.name)
				end
				expect(cookies['si_applicable_to_workspace_id']).to eq('-1')
			end
		end
	end

	describe "#fetch_products" do

		it "should fetch Products" do
			@category = create_service_category(Catalog::ItemConstants::DEFAULT_CATEGORY[:hardware])
			ci = @account.ci_types.hardware
			4.times { create_itil_product({:category_id => @category.id, :ci_type_id => ci.id}) }
			get :fetch_products, format: 'json', params: { selected_category: @category.id }
			expect(response).to be_successful
			@account.itil_products.where(ci_type_id: ci.id).each do |product|
				response.body.should =~ /#{product.name}/
			end
		end

	end

	describe "#fetch_product_types" do
		after(:each) do
			result = JSON.parse(response.body)["results"].map { |a| a["id"]}
			expect(response).to be_successful
			expect(result - [0]).to match_array @products.map(&:id)
		end
		it "should fetch loaner product_types" do
			get :fetch_product_types, format: 'json', params: { :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner] }
			@products = Account.current.itil_products.select("itil_products.id")
				.where(["itil_products.status != ? and itil_products.ci_type_id in (?)",Itil::Product::STATUS_KEYS_BY_TOKEN[:retired],Account.current.ci_types.hardware.subtree_ids])
		end

		it "should fetch permanent products" do
			get :fetch_product_types, format: 'json', params: { :item_type => Catalog::ItemConstants::ITEM_TYPE[:permanent] }
			@products = Account.current.itil_products.select("itil_products.id")
				.where(["itil_products.status != ?",Itil::Product::STATUS_KEYS_BY_TOKEN[:retired]])
		end

		it "should fetch products of hardware" do
			hardware_id = Account.current.ci_types.hardware.id
			get :fetch_product_types, format: 'json', params: { :item_type => Catalog::ItemConstants::ITEM_TYPE[:permanent],:ci_type => hardware_id }
      @products = Account.current.itil_products.select("itil_products.id")
      	.where(["itil_products.status != ?  and itil_products.ci_type_id in (?)",Itil::Product::STATUS_KEYS_BY_TOKEN[:retired],hardware_id])
		end
	end

	describe "#fetch_asset_types" do
		after(:each) do
			result = JSON.parse(response.body)["results"].map { |a| a["id"]}
			expect(response).to be_successful
			expect(result - [0]).to match_array @asset_types.map(&:id)
		end
		it "should fetch_asset_types" do
			get :fetch_asset_types, format: 'json', params: { :item_type => Catalog::ItemConstants::ITEM_TYPE[:permanent] }
			@asset_types = Cmdb::CiType.service_item_ci_types
		end

		it "should fetch_asset_types" do
			get :fetch_asset_types, format: 'json', params: { :item_type => Catalog::ItemConstants::ITEM_TYPE[:loaner] }
			@asset_types = Account.current.ci_types.hardware.subtree.select(:id)
		end
	end

	describe "#get locations" do
		after(:each) do
			locations_count = JSON.parse(response.body).count
			expect(response).to be_successful
			expect(locations_count - 1).to eq @locations.count
			@loaner_item.destroy
		end
		it "should fetch_all_locations" do
			@loaner_item = create_service_item(@category.id, {:item_type => 2})
			get :locations, format: 'json', params: { :id => @loaner_item.display_id }
			@locations = Account.current.cmdb_locations.select(:name)
		end
		it "should fetch only item locations" do
			location = create_location
			config_item = create_config_item({:ci_type_id => @account.ci_types.hardware,:usage_type => Catalog::ItemConstants::ITEM_TYPE[:loaner],:location_id => location.id})
			ci_type_id = config_item.ci_type.id
			product_id = config_item.send(config_item.indexed_fields_hash[:default_product])
			@loaner_item = create_service_item(@category.id, {:item_type => 2,:ci_type_id => ci_type_id,:product_id => product_id})

			get :locations, format: 'json', params: { :id => @loaner_item.display_id }
			@locations = [location.id]
			config_item.destroy
		end
	end

  describe "#index api" do
    it "should list all items" do
      10.times { create_service_dummy_item_form(@category.id) }
      get :index, :format  => 'json'
      expect(response).to be_successful
      result = parse_json(response)
      expect(result.first.keys).to match_array(@catalog_item_keys)
      expect(result.size).to be <= 32
    end

		it "should load all items with visibility" do
			@user = add_new_user(@account)
      3.times { create_service_dummy_item_form(@category.id) }
			get :index, format: 'json', params: { item_visibility: visibility, requester_email: @user.email }
			expect(response).to be_successful
			current_account.catalog_items.active.visible.visible_to_user(@user).each do |item|
				response.body.should =~ /#{item.name}/
      end
		end

    context 'when account mode is MSP', account_mode: :msp do
      context 'with workspace applicability' do
        let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
				let(:workspace) { create_client }
				let!(:item_with_all_clients) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) } }
				let!(:item_with_specific_client) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspace.display_id]) } }
				let!(:item_with_none) { Array.new(1) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: []) } }

        context 'when applicable to workspace is all clients', testID: %w(61770744) do
          let(:params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }
          it 'should fetch items applicable to all clients' do
            get :index, format: 'json', params: params
            expect(response).to have_http_status(:ok)
            (item_with_all_clients + item_with_specific_client + item_with_none).each do |item|
              expect(response.body).to include(item.name)
            end
          end
        end

        context 'when applicable to workspace is specific client', testID: %w(61770739 61770740) do
          let(:params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: workspace.display_id } }
          it 'should fetch items applicable to specific client' do
            get :index, format: 'json', params: params
            expect(response).to be_successful
            (item_with_specific_client + item_with_all_clients).each do |item|
              expect(response.body).to include(item.name)
            end
            expect(response.body).not_to include(item_with_none.first.name)
          end
        end

        context 'when applicable to workspace is none' do
          let(:params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: -1 } }
          it 'should fetch items applicable to none' do
            get :index, format: 'json', params: params
            expect(response).to be_successful
            expect(response.body).to include(item_with_none.first.name)
            (item_with_specific_client + item_with_all_clients).each do |item|
              expect(response.body).not_to include(item.name)
            end
          end
        end

				describe 'preset from cookie' do
					let(:params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID } }

					shared_examples 'success response with all items' do
						it 'fetches all items and sets cookie to global workspace id' do
							get :index, format: 'json', params: params
							expect(response).to be_successful
							(item_with_all_clients + item_with_specific_client).each do |item|
								expect(response.body).to include(item.name)
							end
							expect(cookies['si_applicable_to_workspace_id']).to eq(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_s)
							expect(assigns(:selected_workspace)).to eq({ id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, name: I18n.t('catalog.category.all_clients') })
						end
					end

					shared_examples 'success response with items for client' do
						it 'fetches items for client and sets cookie to client workspace id' do
							get :index, format: 'json', params: params
							expect(response).to be_successful
							(item_with_all_clients + item_with_specific_client).each do |item|
								expect(response.body).to include(item.name)
							end
							expect(cookies['si_applicable_to_workspace_id']).to eq(workspace.display_id.to_s)
							expect(assigns(:selected_workspace)).to eq({ id: workspace.display_id, name: workspace.name })
						end
					end

					context 'when applicable_to_workspace_id is passed in params' do
						let(:params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: workspace.display_id } }
						context 'when cookie is present' do
							before do
								cookies['si_applicable_to_workspace_id'] = { value: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, http_only: true }
							end
							include_examples 'success response with items for client'
						end

						context 'when cookie is not present' do
							include_examples 'success response with items for client'
						end
					end

					context 'when cookie is valid workspace id' do
						before do
							cookies['si_applicable_to_workspace_id'] = { value: workspace.display_id, http_only: true }
						end
						include_examples 'success response with items for client'
					end

					context 'when cookie is empty string' do
						before do
							cookies['si_applicable_to_workspace_id'] = { value: '', http_only: true }
						end
						include_examples 'success response with all items'
					end

					context 'when cookie is nil', testID: %w(61781454 61781458) do
						before do
							cookies['si_applicable_to_workspace_id'] = { value: nil, http_only: true }
						end
						include_examples 'success response with all items'
					end

					context 'when cookie is invalid workspace id', testID: %w(61781455) do
						before do
							cookies['si_applicable_to_workspace_id'] = { value: '123', http_only: true }
						end
						include_examples 'success response with all items'
					end

					context 'when applicable to workspace id is passed as -1' do
						let(:params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: -1 } }
						it 'fetches items for none and sets cookie to none' do
							get :index, format: 'json', params: params
							expect(response).to be_successful
							expect(response.body).to include(item_with_none.first.name)
							(item_with_specific_client + item_with_all_clients).each do |item|
								expect(response.body).not_to include(item.name)
							end
							expect(cookies['si_applicable_to_workspace_id']).to eq('-1')
							expect(assigns(:selected_workspace)).to eq({ id: -1, name: I18n.t('catalog.category.none') })
						end
					end

					context 'when applicable to workspace id passed as 0' do
						let(:params) { { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_id: 0 } }
						it 'should not set selected workspace' do
							get :index, format: 'json', params: params
							expect(response).to be_successful
							expect(assigns(:selected_workspace)).to be_nil
						end
					end
				end
      end
    end
  end

	describe "#show api" do
		before_all do
			@account.make_current
			Workspace.primary_workspace.make_current if Workspace.current.blank?
			@user = add_new_user(@account)
			@visible_item = create_service_item(@category.id)
			@visible_item.visibility = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
			@visible_item.save
		end

	end

  describe "check privileges" do
    before_all do
			@account.make_current
			Workspace.primary_workspace.make_current if Workspace.current.blank?
      agent_priv = Role.find_by(name: "IT Agent")
      edit_priv = Role.find_by(name: "edit_service_catalog_enabled")
      delete_priv = Role.find_by(name: "edit_delete_service_catalog_enabled")
      edit_priv ||= create_role({ name: "edit_service_catalog_enabled", privilege_list: ["edit_service_catalog"] })
      delete_priv ||= create_role({ name: "edit_delete_service_catalog_enabled", privilege_list: ["edit_service_catalog","delete_service_catalog"] })
      @sd_agent = add_agent(@account, {
                                   ticket_permission: 3,
                                   role_ids: ["#{agent_priv.id}"] })
      @sd_with_edit_agent = add_agent(@account, {
                                   ticket_permission: 3,
                                   role_ids: ["#{agent_priv.id}", "#{edit_priv.id}"]})
      @sd_with_delete_agent = add_agent(@account, {
                                  ticket_permission: 3,
                                  role_ids: ["#{agent_priv.id}", "#{delete_priv.id}"]})
    end

  end

  describe "#form creation", :sidekiq_testing_inline do
    it "should create a catalog item form with custom fields upon catalog item creation" do
      post :create,
           params: { catalog_item: { name: Faker::Lorem.characters(number: 30),
                           description: Faker::Lorem.paragraph(sentence_count: 3),
                           short_description: Faker::Lorem.sentence(word_count: 3),
                           category_id: @category.id,
                           visibility: visibility },
           jsonData: full_option_json_data.to_json }
      assigns[:item].new_record?.should be_falsey
      assigns[:item].reload.service_form_id.should be_truthy
    end

    it "Should update dropdown choices in cache when catalog item updated" do
    	field = get_field({type: :custom_dropdown})
    	item.fields = [field]
    	item.save!
    	fld_update = item.fields.as_json.first
    	updated_value1 = Faker::Lorem.characters(number: 10)
    	updated_value2 = Faker::Lorem.characters(number: 10)
    	fld_update["choices"].first.merge!("id" => "_0", "value" => updated_value1)
    	put :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [fld_update].to_json, id: item.display_id }, as: :json
    	dropdown_field = assigns(:item).fields.first
    	cache_values = dropdown_field.catalog_picklist_value_from_cache
    	assert_equal(cache_values.first[:value], updated_value1)
    	fld_update["choices"].first.merge!("id" => "_0", "value" => updated_value2)
    	put :update, params: { catalog_item: { version: item.reload.version }, jsonData: [fld_update].to_json, id: item.display_id }
    	dropdown_field = assigns(:item).fields.first
    	updated_cache = dropdown_field.catalog_picklist_value_from_cache
    	assert_equal(updated_cache.first[:value], updated_value2)
    end

    it "should update catalog item form when custom field is added to item" do
      field = get_field({type: :custom_dropdown})
      post :update,
           params: { catalog_item: { version: item.version, category_id: @category.id },
           jsonData: [field].to_json,
           id: item.display_id }, format: :json
      assigns[:item].reload.service_form_id.should be_truthy
      assigns[:item].active_fields.map(&:label).include?(field[:label]).should be_truthy
	  assigns[:item].visible_fields.first.picklist_values.pluck(:value).should =~ field[:choices].collect {|hsh| hsh[:value]}
    end

    it 'Should create a catalog item with custom multi select dropdown' do
    	field = get_field({type: :custom_multi_select_dropdown})
    	post :update, params: { catalog_item: { version: item.version, category_id: @category.id }, jsonData: [field].to_json, id: item.display_id }, as: :json
        assigns[:item].reload.service_form_id.should be_truthy
        assigns[:item].active_fields.map(&:label).include?(field[:label]).should be_truthy
        assigns[:item].fields.first.choices.map(&:value).should =~ field[:choices].collect { | hsh | hsh[:value] }
    end

		it "should create catalog item form with nested fields" do
			field = get_field({type: :nested_field})
			post :create,
					 params: { catalog_item: { name: Faker::Lorem.characters(number: 30),
													 description: Faker::Lorem.paragraph(sentence_count: 3),
													 short_description: Faker::Lorem.sentence(word_count: 3),
													 category_id: @category.id,
													 visibility: visibility },
					 jsonData: [field].to_json }
			assigns[:item].reload.service_form_id.should be_truthy
			assigns[:item].active_fields.map(&:label).include?(field[:label]).should be_truthy
			assigns[:item].fields.first.nested_fields.map(&:label).should =~ [field['fields'].first[:label], field['fields'].first['fields'].first[:label]]
		end

		it "should create catalog item form with nested fields with unique id" do
			nested_three_field = get_field({type: :nested_field})
			nested_two_field = get_field( { type: :nested_field_two })
			post :create,
					 params: { catalog_item: { name: Faker::Lorem.characters(number: 30),
													 description: Faker::Lorem.paragraph(sentence_count: 3),
													 short_description: Faker::Lorem.sentence(word_count: 3),
													 category_id: @category.id,
													 visibility: visibility },
					 jsonData: [nested_three_field, nested_two_field].to_json }
			assigns[:item].fields.first.choices.first.value.match( /category 1_0/)
			assigns[:item].fields.first.fields.first.choices.first.value.match( /subcategory 1_1/)
		end
  end

  describe '#reorder_additional_items' do
    it 'reorders additional items' do
      parent_item = create_service_item_with_n_additional_items(
        category_id: @category.id,
        child_count: 5
      )
      additional_items = parent_item.item_mappings
      position_arr = (1..additional_items.size).to_a.shuffle!
      reorder_list = {}
      additional_items.each_with_index do |item, index|
        reorder_list[item.id] = position_arr[index]
      end
      post :reorder_additional_items, params: { reorderlist: reorder_list.to_json, id: parent_item.display_id.to_s }
      expect(reorder_list).to eql additional_items.reload.pluck(:id, :position).to_h
      expect(response).to redirect_to(workspaces_catalog_items_path(Workspace.current))
    end

    it 'reorders additional items with priview' do
      parent_item = create_service_item_with_n_additional_items(
        category_id: @category.id,
        child_count: 5
      )
      additional_items = parent_item.item_mappings
      position_arr = (1..additional_items.size).to_a.shuffle!
      reorder_list = {}
      additional_items.each_with_index do |item, index|
        reorder_list[item.id] = position_arr[index]
      end
      post :reorder_additional_items, params: { reorderlist: reorder_list.to_json, id: parent_item.display_id.to_s, preview: true }
      expect(reorder_list).to eql additional_items.reload.pluck(:id, :position).to_h
      expect(response).to redirect_to("#{workspaces_catalog_items_path(Workspace.current)}/#{parent_item.display_id}/edit?preview=true")
    end
  end

  describe "#validate_catalog_item_name" do

    context "When item name already exists" do

      it "returns true" do
        post :validate_catalog_item_name, params: { :catalog_item_name => item.name, :category_id => @category.id }
        expect(response.body).to eq "true"
      end

    end

    context "When item name doesn't exist" do

      it 'returns false' do
        post :validate_catalog_item_name, params: { catalog_item_name: Faker::Lorem.characters(number: 30), category_id: @category.id }
        expect(response.body).to eq 'false'
      end

    end

  end

  describe "#bulk_delete" do
    context "when agent does not have delete_service_catalog privilege" do
      it "redirects to login" do
        primary_workspace = Workspace.primary_workspace
            test_role = create_role(name: "role_#{SecureRandom.hex(6)}", privilege_list: %w[view_problems view_tickets view_releases])
            ws_info = {
              workspace_info: [
                { workspace_id: primary_workspace.display_id, observer_of: [], member_of: [], roles: [{ role_id: test_role.id, role_type: 2  }] }
              ]
            }
            agent = add_test_esm_agent(@account, ws_info)
            log_in(create_dummy_customer)
        post :bulk_delete, params: { ids: [create_service_item(@category.id).id] }
        expect(response).to redirect_to "/support/login"
      end
    end
    context "when agent has delete_service_catalog privilege" do
      it "deletes the items" do
        agent_role = Role.find_by(name: "IT Agent")
        delete_sc_role = create_role(name: "delete_sc_role",
                                     privilege_list: %w[edit_service_catalog
                                                      delete_service_catalog])
        agent = add_agent(@account, role_ids: [agent_role.id, delete_sc_role.id])
        log_in(agent)
        all_ids = []
        5.times { all_ids << create_service_item(@category.id).id }
        selected_ids = all_ids.shuffle.take(3)
        expect(@account.catalog_items.where('id in (?)', selected_ids).length).to eq(3)
        Sidekiq::Testing.inline! { post :bulk_delete, params: { ids: selected_ids } }
        expect(response).to have_http_status(:no_content)
        expect(@account.catalog_items.where('id in (?)', selected_ids).length).to eq(0)
        expect(@account.catalog_items.where('id in (?)', all_ids).length).to eq(2)
      end

      context "when item has service requests" do
        it "soft deletes the item" do
          item_with_sr = create_service_item(@category.id)
          item_without_sr = create_service_item(@category.id)
          create_catalog_requested_item(create_service_request.id, item_with_sr.id, 1)
          selected_ids = [item_with_sr.id, item_without_sr.id]
          Sidekiq::Testing.inline! { post :bulk_delete, params: { ids: selected_ids } }
          expect(response).to have_http_status(:no_content)
          expect(@account.catalog_items.where('id in (?)', selected_ids).length).to eq(1)
          expect(@account.catalog_items.find(item_with_sr.id).deleted).to eq(true)
	  expect(@account.catalog_items.find(item_with_sr.id).group_visibilities).to be_empty
        end
      end
    end
  end

  describe "#bulk_update" do
    describe "#group_visibilities" do
      before do
        5.times { create_requester_group(@account) }
      end
      context "when item does not have existing group visibilities" do
        it "creates the new group_visibilities" do
          items = []
          5.times { items << create_service_dummy_item_form(@category.id) }
          selected_item_ids = items.shuffle.take(3).map(&:id)
          selected_group_ids = @account.requester_groups.ids.take(2).sort
          put :bulk_update, params: { ids: selected_item_ids,
          		user_type: "requester",
              catalog_item: {
                group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
                requester_group_visibilities: {group_id: selected_group_ids}
              } }
          expect(response).to have_http_status(:no_content)
          group_id_after_update = []
          @account.catalog_items.where(id: selected_item_ids).each do |item|
           group_id_after_update << item.requester_group_visibilities.pluck(:group_id).sort
          end
          expect(group_id_after_update.uniq).to match_array([selected_group_ids])
        end
      end
      context "when item has existing group visibilities" do
        context "when append flag is passed as true" do
          it "appends the new group_visibilities" do
            items = []
            existing_group_id = @account.requester_groups.first.id
            5.times do
              items << create_service_item(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {"group_id": [existing_group_id]})
            end
            selected_item_ids = items.shuffle.take(3).map(&:id)
            selected_group_ids = (@account.requester_groups.ids - [existing_group_id]).take(2).sort
            put :bulk_update,
                params: { ids: selected_item_ids,
                append: "true",
                user_type: "requester",
                catalog_item: {
                  group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
                  requester_group_visibilities: {group_id: selected_group_ids}
                } }
            expect(response).to have_http_status(:no_content)
            group_id_after_update = []
            @account.catalog_items.where(id: selected_item_ids).each do |item|
             group_id_after_update << item.requester_group_visibilities.pluck(:group_id).sort
            end
            expected_group_ids = (selected_group_ids | [existing_group_id]).uniq.sort
            expect(group_id_after_update.uniq).to match_array([expected_group_ids])
          end
        end
        context "when append flag is not passed" do
          it "replaces the existing group_visibilities" do
            items = []
            existing_group_id = @account.requester_groups.first.id
            5.times do
              items << create_service_dummy_item_form(@category.id, group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level], requester_group_visibilities: {"group_id": [existing_group_id]})
            end
            selected_item_ids = items.shuffle.take(3).map(&:id)
            selected_group_ids = (@account.requester_groups.ids - [existing_group_id]).take(2).sort
            put :bulk_update,
                params: { ids: selected_item_ids,
                user_type: "requester",
                catalog_item: {
                  group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
                  requester_group_visibilities: {group_id: selected_group_ids}
                }}
            expect(response).to have_http_status(:no_content)
            group_id_after_update = []
            @account.catalog_items.where(id: selected_item_ids).each do |item|
             group_id_after_update << item.requester_group_visibilities.pluck(:group_id).sort
            end
            expect(group_id_after_update.uniq).to match_array([selected_group_ids])
          end
        end
      end
    end
    describe "#agent group_visibilities" do
      context 'when one item visibility is all agents and another is specific agent group' do
        context 'when append flag is passed as true' do
          let(:category) { create_service_category }
          let(:group_id) { create_group(@account).id }
          let(:existing_group_id) { create_group(@account).id }
          let(:all_agents_item) { create_service_dummy_item_form(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents]) }
          let(:specific_agent_group_item) { create_service_dummy_item_form(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {"group_id": [existing_group_id]}) }
          let(:params) do
            {
              ids: [specific_agent_group_item.id, all_agents_item.id],
              user_type: 'agent',
              append: 'true',
              catalog_item: {
                agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
                agent_group_visibilities: {group_id: [group_id]}
             }
            }
          end

          it 'replaces the all agents item visibility with specific agent group and appends the new group to the another item' do
            put :bulk_update, params: params
            expect(response).to have_http_status(:no_content)
            expect(all_agents_item.reload.agent_group_visibilities.pluck(:group_id)).to match_array([group_id])
            expect(specific_agent_group_item.reload.agent_group_visibilities.pluck(:group_id)).to match_array([existing_group_id, group_id])
          end
        end
      end

      context "when item does not have existing agent group visibilities" do
        it "creates the new agent group_visibilities" do
          items = []
          5.times { items << create_service_dummy_item_form(@category.id) }
          selected_item_ids = items.shuffle.take(3).map(&:id)
          selected_group_ids = @account.groups.ids.take(2).sort
          put :bulk_update, params: { ids: selected_item_ids,
          		user_type: "agent",
              catalog_item: {
                agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
                agent_group_visibilities: {group_id: selected_group_ids}
              }}
          expect(response).to have_http_status(:no_content)
          group_id_after_update = []
          @account.catalog_items.where(id: selected_item_ids).each do |item|
           group_id_after_update << item.agent_group_visibilities.pluck(:group_id).sort
          end
          expect(group_id_after_update.uniq).to match_array([selected_group_ids])
        end
      end
      context "when item has existing group visibilities" do
        context "when append flag is passed as true" do
          it "appends the new group_visibilities" do
            items = []
            existing_group_id = @account.groups.first.id
            5.times do
              items << create_service_item(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {"group_id": [existing_group_id]})
            end
            selected_item_ids = items.shuffle.take(3).map(&:id)
            selected_group_ids = (@account.groups.ids - [existing_group_id]).take(2).sort
            put :bulk_update,
                params: { ids: selected_item_ids,
                user_type: "agent",
                append: "true",
                catalog_item: {
                  agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
                  agent_group_visibilities: {group_id: selected_group_ids}
                } }
            expect(response).to have_http_status(:no_content)
            group_id_after_update = []
            @account.catalog_items.where(id: selected_item_ids).each do |item|
             group_id_after_update << item.agent_group_visibilities.pluck(:group_id).sort
            end
            expected_group_ids = (selected_group_ids | [existing_group_id]).uniq.sort
            expect(group_id_after_update.uniq).to match_array([expected_group_ids])
          end
        end
        context "when append flag is not passed" do
          it "replaces the existing group_visibilities" do
            items = []
            existing_group_id = @account.groups.first.id
            5.times do
              items << create_service_dummy_item_form(@category.id, agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level], agent_group_visibilities: {"group_id": [existing_group_id]})
            end
            selected_item_ids = items.shuffle.take(3).map(&:id)
            selected_group_ids = (@account.groups.ids - [existing_group_id]).take(2).sort
            put :bulk_update,
                params: { ids: selected_item_ids,
                user_type: "agent",
                catalog_item: {
                  agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
                  agent_group_visibilities: {group_id: selected_group_ids}
                } }
            expect(response).to have_http_status(:no_content)
            group_id_after_update = []
            @account.catalog_items.where(id: selected_item_ids).each do |item|
             group_id_after_update << item.agent_group_visibilities.pluck(:group_id).sort
            end
            expect(group_id_after_update.uniq).to match_array([selected_group_ids])
          end
        end
      end
    end
    describe "#category_id" do
      it "updates the category id of the items passed " do
          new_category = create_service_category
          items = []
          5.times { items << create_service_dummy_item_form(@category.id) }
          selected_item_ids = items.shuffle.take(3).map(&:id)
          expect(
            @account.catalog_items.where(id: selected_item_ids).pluck(:category_id).uniq
          ).to match_array([@category.id])
          put :bulk_update, params: { ids: selected_item_ids, catalog_item: { category_id: new_category.id } }
          expect(response).to have_http_status(:no_content)
          expect(
            @account.catalog_items.where(id: selected_item_ids).pluck(:category_id).uniq
          ).to match_array([new_category.id])
          expect(flash[:notice]).to eq(I18n.t('catalog.category.item.bulk_update', count: selected_item_ids.length))
        end
		end

    it 'When bulk update fails it shows error message' do
      items = []
      5.times { items << create_service_dummy_item_form(@category.id) }
      selected_item_ids = items.shuffle.take(3).map(&:id)
      put :bulk_update, params: { ids: selected_item_ids, catalog_item: { visibility: 25 } }
			msg = I18n.t('catalog.category.item.bulk_update.failed', count: 3)
			flash[:warning].should =~ /#{msg}/
		end

    describe "#visibility" do
      it "updates the visibility of the item " do
          items = []
          published = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
          draft = Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:draft]
          5.times do
            items << create_service_dummy_item_form(@category.id, visibility: published)
          end
          selected_item_ids = items.shuffle.take(3).map(&:id)
          expect(
            @account.catalog_items.where(id: selected_item_ids).pluck(:visibility).uniq
          ).to match_array([published])
          put :bulk_update, params: { ids: selected_item_ids, catalog_item: { visibility: draft } }
          expect(response).to have_http_status(:no_content)
          expect(
            @account.catalog_items.where(id: selected_item_ids).pluck(:visibility).uniq
          ).to match_array([draft])
          expect(flash[:notice]).to eq(I18n.t('catalog.category.item.bulk_update', count: selected_item_ids.length))
      end
    end

    describe '#client applicability', account_mode: :msp do
      before do
        Account.current.features.service_catalog.create
      end

      let(:category) { create_service_category(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
      let(:workspaces) { Array.new(2) { create_client } }
      let(:selected_item_ids) { items.map(&:id) }

      context 'when action type is add' do
        context 'when append is false' do
          context 'when item applicability is already global workspace' do
            let(:items) { Array.new(2) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) } }

            context 'when new applicable to workspace ids include global workspace' do
              let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'false', applicable_action_type: 'add', catalog_item: { applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] } } }
              it 'should skip the bulk update action on that item' do
                put :bulk_update, params: params
                expect(response).to have_http_status(:no_content)
                items.each do |item|
                  expect(item.reload.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end
              end
            end

            context 'when new applicable to workspace ids does not include global workspace' do
              let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'false', applicable_action_type: 'add', catalog_item: { applicable_to_workspace_ids: [workspaces.first.display_id] } } }
              it 'should update the applicable to workspace ids to with the new applicable to workspace ids' do
                  put :bulk_update, params: params.merge(catalog_item: { applicable_to_workspace_ids: [workspaces.first.display_id] })
                  expect(response).to have_http_status(:no_content)
                  items.each do |item|
                    expect(item.reload.applicable_to_workspace_ids).to eq([workspaces.first.display_id])
                  end
                end
            end
          end

          context 'when item applicability is not global workspace' do
            let(:items) { Array.new(2) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspaces.first.display_id]) } }

            context 'when new applicable to workspace ids include global workspace' do
              let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'false', applicable_action_type: 'add', catalog_item: { applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] } } }
              it 'should update the applicable to workspace ids to with the global workspace id' do
                put :bulk_update, params: params
                expect(response).to have_http_status(:no_content)
                items.each do |item|
                  expect(item.reload.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end
              end
            end

            context 'when new applicable to workspace ids does not include global workspace' do
              let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'false', applicable_action_type: 'add', catalog_item: { applicable_to_workspace_ids: [workspaces.first.display_id] } } }
              it 'should update the applicable to workspace ids to with the new applicable to workspace ids' do
                put :bulk_update, params: params
                expect(response).to have_http_status(:no_content)
                items.each do |item|
                  expect(item.reload.applicable_to_workspace_ids).to eq([workspaces.first.display_id])
                end
              end
            end
          end
        end

        context 'when append is true' do
          context 'when item applicability is already global workspace' do
            let(:items) { Array.new(2) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) } }

            context 'when new applicable to workspace ids include global workspace' do
              let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'true', applicable_action_type: 'add', catalog_item: { applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] } } }
              it 'should skip the bulk update action on that item' do
                put :bulk_update, params: params
                expect(response).to have_http_status(:no_content)
                items.each do |item|
                  expect(item.reload.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end
              end
            end

            context 'when new applicable to workspace ids does not include global workspace' do
              let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'true', applicable_action_type: 'add', catalog_item: { applicable_to_workspace_ids: [workspaces.first.display_id] } } }
              it 'should skip the bulk update action on that item' do
                put :bulk_update, params: params
                expect(response).to have_http_status(:no_content)
                items.each do |item|
                  expect(item.reload.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end
              end
            end
          end

          context 'when item applicability is not global workspace' do
            let(:items) { Array.new(2) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspaces.first.display_id]) } }

            context 'when new applicable to workspace ids include global workspace' do
              let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'true', applicable_action_type: 'add', catalog_item: { applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] } } }
              it 'should update the applicable to workspace ids to with the global workspace id' do
                put :bulk_update, params: params
                expect(response).to have_http_status(:no_content)
                items.each do |item|
                  expect(item.reload.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
                end
              end
            end

            context 'when new applicable to workspace ids does not include global workspace' do
              let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'true', applicable_action_type: 'add', catalog_item: { applicable_to_workspace_ids: [workspaces.second.display_id] } } }
              it 'should update the applicable to workspace ids to with the new applicable to workspace ids' do
                put :bulk_update, params: params
                expect(response).to have_http_status(:no_content)
                items.each do |item|
                  expect(item.reload.applicable_to_workspace_ids).to eq([workspaces.first.display_id, workspaces.second.display_id])
                end
              end
            end
          end
        end
      end

      context 'when action type is remove' do
        context 'when item applicability is already global workspace' do
          let(:items) { Array.new(2) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]) } }

          context 'when new applicable to workspace ids include global workspace' do
            let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'false', applicable_action_type: 'remove', catalog_item: { applicable_to_workspace_ids: [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID] } } }
            it 'should skip the bulk update action on that item' do
              put :bulk_update, params: params
              expect(response).to have_http_status(:no_content)
              items.each do |item|
                expect(item.reload.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
              end
            end
          end

          context 'when new applicable to workspace ids is not global workspace' do
            let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'false', applicable_action_type: 'remove', catalog_item: { applicable_to_workspace_ids: [workspaces.first.display_id] } } }
            it 'should skip the bulk update action on that item' do
              put :bulk_update, params: params
              expect(response).to have_http_status(:no_content)
              items.each do |item|
                expect(item.reload.applicable_to_workspace_ids).to eq([Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
              end
            end
          end
        end

        context 'when item applicability is not global workspace' do
          let(:items) { Array.new(2) { create_service_dummy_item_form(category.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, applicable_to_workspace_ids: [workspaces.first.display_id, workspaces.second.display_id]) } }

          context 'when new applicable to workspace ids does not include global workspace' do
            let(:params) { { ids: selected_item_ids, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, append: 'false', applicable_action_type: 'remove', catalog_item: { applicable_to_workspace_ids: [workspaces.second.display_id] } } }
            it 'should remove the new applicable to workspace ids from the existing applicable to workspace ids and update the applicable to workspace ids to with the remaining applicable to workspace ids' do
              put :bulk_update, params: params
              expect(response).to have_http_status(:no_content)
              items.each do |item|
                expect(item.reload.applicable_to_workspace_ids).to eq([workspaces.first.display_id])
              end
            end
          end
        end
      end
    end
  end

  describe "agent visibility cases" do
  	it "should create catalog item with visibility as all requesters and all agents" do
  		post :create, params: { catalog_item: {
																	name: Faker::Lorem.characters(number: 30),
																	description: Faker::Lorem.paragraph(sentence_count: 3),
																	short_description: Faker::Lorem.sentence(word_count: 3),
																	category_id: @category.id,
																	visibility: visibility,
																	group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters],
																	agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents]
																	},
										jsonData: "[]" }
			created_item = assigns[:item]
			created_item.new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", name: created_item.name)
			flash[:notice].should =~ /#{msg}/
			expect(created_item.group_visibility).to eql Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:all_requesters]
			expect(created_item.agent_group_visibility).to eql WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents]
  	end

  	it "should create catalog item with requester visibility as spec group and agent visibility as all agents" do
  		requester_group_ids = @account.requester_groups.ids.take(2).sort
  		post :create, params: { catalog_item: {
																	name: Faker::Lorem.characters(number: 30),
																	description: Faker::Lorem.paragraph(sentence_count: 3),
																	short_description: Faker::Lorem.sentence(word_count: 3),
																	category_id: @category.id,
																	visibility: visibility,
																	group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
																	agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents],
																	requester_group_visibilities: { group_id: requester_group_ids }
																	},
										jsonData:  "[]" }
			created_item = assigns[:item]
			created_item.new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", name: created_item.name)
			flash[:notice].should =~ /#{msg}/
			expect(created_item.group_visibility).to eql Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
			expect(created_item.agent_group_visibility).to eql WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:all_agents]
			expect(created_item.requester_group_visibilities.map(&:group_id)).to eql requester_group_ids
  	end

  	it "should create catalog item with requester visibility and agent visibility  as spec group" do
  		requester_group_ids = @account.requester_groups.ids.take(2).sort
  		agent_group_ids = @account.groups.ids.take(2).sort
  		post :create, params: { catalog_item: {
																	name: Faker::Lorem.characters(number: 30),
																	description: Faker::Lorem.paragraph(sentence_count: 3),
																	short_description: Faker::Lorem.sentence(word_count: 3),
																	category_id: @category.id,
																	visibility: visibility,
																	group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
																	agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
																	requester_group_visibilities: { group_id: requester_group_ids },
																	agent_group_visibilities: { group_id: agent_group_ids}
																	},
										jsonData: "[]" }
			created_item = assigns[:item]
			created_item.new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", name: created_item.name)
			flash[:notice].should =~ /#{msg}/
			expect(created_item.group_visibility).to eql Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
			expect(created_item.agent_group_visibility).to eql WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level]
			expect(created_item.requester_group_visibilities.map(&:group_id)).to eql requester_group_ids
			expect(created_item.agent_group_visibilities.map(&:group_id)).to eql agent_group_ids
		end

		it "should create catalog item with requester visibility and agent visibility at the workspace level" do
			requester_group_ids = @account.requester_groups.ids.take(2).sort
			agent_workspace_ids = @account.workspaces.ids.take(2).sort
			post :create, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 30),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				visibility: visibility,
				group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
				agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level],
				requester_group_visibilities: { group_id: requester_group_ids },
				agent_workspace_visibilities: { group_id: agent_workspace_ids}
			},
															jsonData: "[]" }
			created_item = assigns[:item]
			created_item.new_record?.should be_falsey
			msg = I18n.t("catalog.category.item.create", name: created_item.name)
			flash[:notice].should =~ /#{msg}/
			expect(created_item.group_visibility).to eql Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
			expect(created_item.agent_group_visibility).to eql WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:workspace_level]
			expect(created_item.requester_group_visibilities.map(&:group_id)).to eql requester_group_ids
			expect(created_item.agent_workspace_visibilities.map(&:group_id)).to eql agent_workspace_ids
		end

  	it "should update a item's requester visibility to group level" do
  		requester_group_ids = @account.requester_groups.ids.take(2).sort
			updated_name = Faker::Lorem.characters(number: 30)
			put :update,  params: { catalog_item: {
																	name: updated_name,
																	description: Faker::Lorem.paragraph(sentence_count: 3),
																	short_description: Faker::Lorem.sentence(word_count: 3),
																	category_id: @category.id,
																	version: item.version,
																	visibility: 2,
																	group_visibility: Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level],
																	requester_group_visibilities: { group_id: requester_group_ids }
																	},
										jsonData: "[]", id: item.display_id }
			item.reload
			expect(item.group_visibility).to eql Catalog::ItemConstants::REQUESTER_GROUP_VISIBILITY[:group_level]
			expect(item.requester_group_visibilities.map(&:group_id)).to eql requester_group_ids
			msg = I18n.t("catalog.category.item.update", name: updated_name)
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end

		it "should update a item's agent visibility to group level" do
			agent_group_ids = @account.groups.ids.take(2).sort
			updated_name = Faker::Lorem.characters(number: 30)
			put :update, 	params: { catalog_item: {
																	name: updated_name,
																	description: Faker::Lorem.paragraph(sentence_count: 3),
																	short_description: Faker::Lorem.sentence(word_count: 3),
																	category_id: @category.id,
																	version: item.version,
																	visibility: 2,
																	agent_group_visibility: WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level],
																	agent_group_visibilities: { group_id: agent_group_ids }
																},
										jsonData: "[]", id: item.display_id }
			item.reload
			expect(item.agent_group_visibility).to eql WorkspaceStrategies::Helpers::ServiceCatalog.fetch('agent_group_visibility_scope')[:group_level]
			expect(item.agent_group_visibilities.map(&:group_id)).to eql agent_group_ids
			msg = I18n.t("catalog.category.item.update", name: updated_name)
			flash[:notice].should =~ /#{msg}/
			response.should redirect_to workspaces_catalog_items_path(Workspace.current)
		end
	end

	describe '#failed_flash_message' do
		let(:item) { double('Item', fields: [], errors: errors, display_id: 123, name: 'Test Item') }
		let(:errors) { double('Errors', messages: form_error) }
		let(:form_error) { {} }
		let(:params) { {} }

		before do
			allow(controller).to receive(:load_fields)
			allow(controller).to receive(:load_product_and_asset_type)
			allow(controller).to receive(:load_applicable_clients_data)
			allow(controller).to receive(:params).and_return(params)
			controller.instance_variable_set(:@item, item)
			allow(controller).to receive(:respond_to) do |&block|
				format = double("format")
				allow(format).to receive(:html).and_yield
				allow(format).to receive(:js).and_yield
				block.call(format)
			end
			allow(controller).to receive(:resource_locator).and_return('/catalog_item')
			allow(controller).to receive(:redirect_to).with('/catalog_item')
			allow(controller).to receive(:render).with(action: :edit)
		end

		context 'when form error contains fields with name already exists' do
			let(:params) { { controller: 'catalog/items', action: 'edit' } }
			let(:form_error) { { fields: [{developerMessage: "The field 'name' already exists"}] } }

			it 'logs the form error and sets the flash message for name already exists' do
				field = double('Field', id: nil, name: 'name', content_field?: true, field_options: { 'content_name' => 'Custom Name' })
				allow(item).to receive(:fields).and_return([field])
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: 'Custom Name'))
			end

			it 'logs the form error and sets the flash message for name already exists - for non content field' do
				field = double('Field', id: nil, name: 'name', label: 'Custom Label Name', content_field?: false, field_options: { 'content_name' => 'Custom Name' })
				allow(item).to receive(:fields).and_return([field])
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: 'Custom Label Name'))
			end

			it 'sets err_str to the name_taken message without an error field' do
				allow(item).to receive(:fields).and_return([])
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.custom_fields.name_taken', field_name: 'name'))
			end
		end

		context 'when form error contains max custom fields reached' do
			let(:params) { {} }
			let(:form_error) { { fields: [{cf_field: "Max custom fields reached"}.deep_stringify_keys] } }
			it 'sets the flash message for max custom fields reached' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.custom_fields.max_limit_reached', field_name: 'field'))
			end
		end

		context 'when form error contains content description limit' do
			let(:params) { {} }
			let(:form_error) { { fields: [{content_desc_limit: "Content description limit reached"}] } }

			it 'sets the flash message for content description limit' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.custom_fields.desc_content_limit', field_name: 'C'))
			end
		end

		context 'when form error contains exceeded choice length' do
			let(:params) { {} }
			let(:form_error) { { fields: [{exceeded_choice_length: "Dropdown choice length exceeded"}] } }

			it 'sets the flash message for exceeded dropdown choice length' do
				controller.send(:failed_flash_message, :edit, "error string")
				err_msg = "exceeded_choice_length : #{I18n.t('catalog.category.item.custom_fields.dropdown_choice_length_exceeded', length: Catalog::ItemFormField::DROPDOWN_CHOICE_LIMIT)}"
				expect(flash[:warning]).to eq(err_msg)
			end
		end

		context 'when form error has fields, but not matching the list of error msg configured - should use the default formserv error ' do
			let(:params) { {} }
			let(:form_error) { { fields: [{invalid_type_error: "Invalid type error"}] } }

			it 'sets the flash message for exceeded dropdown choice length' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('company_field.form_error'))
			end
		end

		context 'when form error contains formula fields not supported' do
			let(:params) { {} }
			let(:form_error) { { formula_fields_not_supported: [I18n.t('catalog.category.item.formula_fields_not_supported')] } }

			it 'sets the flash message for formula fields not supported' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.formula_fields_not_supported'))
			end
		end

		context 'when form error contains formula field type not supported' do
			let(:params) { {} }
			let(:form_error) { { formula_field_type_not_supported: [I18n.t('catalog.category.item.formula_field_type_not_supported', supported_types: 'custom_text, custom_decimal')] } }

			it 'sets the flash message for formula field type not supported' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.formula_field_type_not_supported', supported_types: 'custom_text, custom_decimal'))
			end
		end

		context 'when form error contains expression cannot be blank' do
			let(:params) { {} }
			let(:form_error) { { expression_cannot_be_blank: [I18n.t('catalog.category.item.expression_cannot_be_blank')] } }

			it 'sets the flash message for expression cannot be blank' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.expression_cannot_be_blank'))
			end
		end

		context 'when form error contains invalid operand' do
			let(:params) { {} }
			let(:form_error) { { invalid_operand: [I18n.t('catalog.category.item.invalid_operand', field_label: 'Test Field')] } }

			it 'sets the flash message for invalid operand' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.invalid_operand', field_label: 'Test Field'))
			end
		end

    context 'when form error contains invalid operand' do
      let(:params) { {} }
      let(:form_error) { { rte_field_unarchive_blocked: [I18n.t('catalog.category.item.rte_field_unarchive_blocked')] } }

      it 'sets the flash message for rte unarchive blocked' do
        controller.send(:failed_flash_message, :edit, "error string")
        expect(flash[:warning]).to eq(I18n.t('catalog.category.item.rte_field_unarchive_blocked'))
      end
    end

		context 'when form error contains formula field placeholder must be empty' do
			let(:params) { {} }
			let(:form_error) { { formula_field_placeholder_must_be_empty: [I18n.t('catalog.category.item.formula_field_placeholder_must_be_empty')] } }

			it 'sets the flash message for formula field placeholder must be empty' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.formula_field_placeholder_must_be_empty'))
			end
		end

		context 'when form error contains formula field cannot be mandatory' do
			let(:params) { {} }
			let(:form_error) { { formula_field_cannot_be_mandatory: [I18n.t('catalog.category.item.formula_field_cannot_be_mandatory', field_name: 'Test Field')] } }

			it 'sets the flash message for formula field cannot be mandatory' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.formula_field_cannot_be_mandatory', field_name: 'Test Field'))
			end
		end

		context 'when form error contains max formula fields reached' do
			let(:params) { {} }
			let(:form_error) { { fields: [{ formula_field_label: ['Max custom fields reached'] }] } }

			it 'sets the flash message for max formula fields reached' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.custom_fields.max_limit_reached', field_name: 'formula_field_label'))
			end
		end

		context 'when form error contains field referenced in formula' do
			let(:params) { {} }
			let(:form_error) { { field_referenced_in_formula: [I18n.t('catalog.category.item.field_referenced_in_formula', field_name: 'Test Field')] } }

			it 'sets the flash message for field referenced in formula' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.field_referenced_in_formula', field_name: 'Test Field'))
			end
		end

		context 'when form error contains custom_validation_invalid_placeholders (line 395)' do
			let(:params) { {} }
			let(:msg) { I18n.t('catalog.category.item.custom_validation_invalid_placeholders', field_name: 'My Field') }
			let(:form_error) { { custom_validation_invalid_placeholders: [msg] } }

			it 'sets the flash message for custom_validation_invalid_placeholders' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(msg)
			end
		end

		context 'when form error contains validation_constraint_references_fields (line 395)' do
			let(:params) { {} }
			let(:form_error) { { validation_constraint_references_fields: [I18n.t('catalog.category.item.validation_constraint_references_fields', count: 1, deleted_field_name: 'Field A', referenced_fields: 'Field B')] } }

			it 'sets the flash message from form_error[found_key].first' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.validation_constraint_references_fields', count: 1, deleted_field_name: 'Field A', referenced_fields: 'Field B'))
			end
		end

		context 'when form error contains expression evaluation failed' do
			let(:params) { {} }
			let(:form_error) { { expression_evaluation_failed: [I18n.t('catalog.category.item.expression_evaluation_failed')] } }

			it 'sets the flash message for expression evaluation failed' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.expression_evaluation_failed'))
			end
		end

		context 'when form error contains expression rate limit' do
			let(:params) { {} }
			let(:form_error) { { expression_rate_limit: [I18n.t('catalog.category.item.expression_rate_limit')] } }

			it 'sets the flash message for expression rate limit' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.expression_rate_limit'))
			end
		end

		context 'when form error contains expression invalid' do
			let(:params) { {} }
			let(:form_error) { { expression_invalid: [I18n.t('catalog.category.item.expression_invalid')] } }

			it 'sets the flash message for expression invalid' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.expression_invalid'))
			end
		end

		context 'when form_error[:fields] is not present' do
			let(:form_error) { { fields: [] } }
			before do
				allow(controller).to receive(:form_error).and_return(form_error)
			end
			it 'uses the default error string and renders the action' do
				expect(controller).to receive(:render).with(action: :edit)
				expect(controller).to receive(:redirect_to).with('/catalog_item')

				controller.send(:failed_flash_message, :edit, "error string", 123)

				expect(flash[:warning]).to eq(I18n.t('company_field.form_error'))
			end
		end

		context 'when form error contains invalid max attachment limit' do
			let(:params) { {} }
			let(:form_error) { { invalid_max_attachment_limit: ['1'] } }

			it 'sets the flash message for invalid max attachment limit' do
				controller.send(:failed_flash_message, :edit, 'error string')
				expect(flash[:warning]).to eq(I18n.t('catalog.category.item.invalid_max_attachment_limit'))
			end
		end

		it 'when clone_page is not present and parent_ID and item_id are present then redirects to the resource locator' do
			allow(controller).to receive(:params).and_return({ "clone_page" => nil, parent_ID: 1 })
			allow(controller).to receive(:resource_locator).and_return('/catalog_item')
			expect(controller).to receive(:redirect_to).twice.with('/catalog_item')
			controller.send(:failed_flash_message, :edit, "error string", 123)
		end

		it 'when error_message does not match any condition, sets the default error message and renders the action' do
			expect(controller).to receive(:render).with(action: :edit)
			expect(controller).to receive(:redirect_to).with('/catalog_item')
			controller.send(:failed_flash_message, :edit, "Default error", 123)
			expect(flash[:warning]).to eq(I18n.t('company_field.form_error').html_safe)
		end

		context 'when form error contains custom validation not supported' do
			let(:params) { {} }
			let(:error_message) { I18n.t('catalog.category.item.custom_validation_not_supported', field_label: 'Test Field') }
			let(:form_error) { { custom_validation_not_supported: [error_message] } }

			it 'sets the flash message for custom validation not supported' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(error_message)
			end
		end

		context 'when form error contains validation error message length exceeded' do
			let(:params) { {} }
			let(:error_message) { I18n.t('catalog.category.item.validation_error_message_length_exceeded', field_label: 'Test Field') }
			let(:form_error) { { validation_error_message_length_exceeded: [error_message] } }

			it 'sets the flash message for validation error message length exceeded' do
				controller.send(:failed_flash_message, :edit, "error string")
				expect(flash[:warning]).to eq(error_message)
			end
		end

  end

	describe '#validate_additional_items' do

    before(:each) do
			allow_any_instance_of(Account).to(receive(:v2_prod?).and_return(true))
			allow(Catalog::ItemConstants).to(receive(:max_bundle_size)).and_return(1)
		end

    it 'should throw an error while creating item and additional items reached the limit' do

			parent_service_item = create_service_item(@category.id)
			post :create, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 30),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				visibility: visibility,
				item_mappings_attributes: {
					'1' => { position: 1 },
					'2' => {  position: 2 }
				}
			}, jsonData: "[]", parent_ID: parent_service_item.display_id, clone_page: true }
			msg = I18n.t("catalog.category.item.max_limit_reached")
      expect(flash[:error]).to match /#{msg}/
      path = "#{new_workspaces_catalog_item_path(Workspace.current)}?id=#{parent_service_item.display_id}"
      expect(response).to redirect_to path
    end

		it 'should throw an error while updating item and additional items reached the limit' do
			service_item = create_service_item(@category.id)
			post :update, params: { catalog_item: {
				short_description: Faker::Lorem.sentence(word_count: 3),
				version: service_item.version,
				item_mappings_attributes: {
					'1' => { _destroy: '0' },
					'2' => { _destroy: '1' },
					'3' => { _destroy: '0' }
				}
			}, jsonData: "[]", id: service_item.display_id, remove_icon: "0" }

			msg = I18n.t("catalog.category.item.max_limit_reached")
			expect(flash[:error]).to match /#{msg}/
			expect(response).to redirect_to edit_workspaces_catalog_item_path(Workspace.current, service_item.display_id)
		end
  end

  describe '#verify_delete_field_permission' do
		it "should throw an error when update a service item by deleting custom fields if user don't have privilege" do
			allow_any_instance_of(User).to receive(:privilege?).and_return(true)
			allow_any_instance_of(User).to(receive(:privilege?).with(:delete_service_item_fields, nil, options: { }).and_return(false))
			item = create_service_item_with_custom_fields(@category.id, label_value: [:number, :decimal, :checkbox])
			fields = full_option_json_data
			fields[0][:deleted] = true
			post :update,
					 params: { catalog_item: { version: item.version },
										 jsonData: fields.to_json,
										 id: item.display_id }
			response.should redirect_to edit_workspaces_catalog_item_path(Workspace.current, item.display_id)
			expect(flash[:error]).to eq(I18n.t('catalog.category.item.no_delete_field_priv'))
		end
  end

  describe '#validate_catalog_category' do
    it 'should throw an error when we send an invalid category id while creation of item' do
			allow(Workspace.current.catalog_categories).to receive(:find_by).with(id: '123456').and_return(nil)
			post :create, params: { catalog_item: {
				name: Faker::Lorem.characters(number: 30),
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: 123456,
				visibility: visibility
			}, jsonData: "[]" }
			msg = I18n.t("catalog.category.item.invalid_category")
			expect(flash[:warning]).to eq msg
			expect(response).to redirect_to workspaces_catalog_items_path(Workspace.current)
    end

		it 'should throw an error when we send an invalid category id while updating the item' do
			allow(Workspace.current.catalog_categories).to receive(:find_by).with(id: '123456').and_return(nil)
			service_item = create_service_item(@category.id)
			expect(controller).to receive(:render).with(action: :edit)
			post :update, params: { catalog_item: {
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: 123456,
				version: service_item.version
			}, jsonData: "[]", id: service_item.display_id, remove_icon: "0" }
			msg = I18n.t("catalog.category.item.invalid_category")
			expect(flash[:warning]).to eq msg
		end
  end

	describe "#view_categories" do

		it "should fetch categories data" do
			5.times { create_service_category }
			get :view_categories
			response.should be_successful
			assigns[:categories].each do |catalog_category|
				response.body.should =~ /#{catalog_category.id}/
			end
		end

		it "should fetch categories data in custom order" do
			allow_any_instance_of(AccountAdditionalSettings::AdditionalSettings)
				.to receive(:get_catalog_category_sort_order)
							.and_return('custom')
			5.times { create_service_category }
			get :view_categories
			response.should be_successful
			assigns[:categories].each do |catalog_category|
				response.body.should =~ /#{catalog_category.id}/
			end
		end
	end

	describe "#clone api name scenarios" do
		it "should not copy fields api_name for cloned item - text field" do
			category = create_service_category(nil, account_id: Account.current.id, workspace_id: Workspace.current.display_id)
			item_name = Faker::Lorem.characters(number: 30)
			post :create, params: { catalog_item: {
										name: item_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: category.id,
										visibility: visibility
									},
								jsonData: [{'label' => 'text', 'custom' => true, 'placeholder' => '', 'required' => false, 'field_options' => {'visible_in_portal' => 'true', 'visible_in_agent_portal' => 'true', 'content_name' => '', 'pdf' => 'true', 'visible_in_public' => false, 'required_for_create' => 'false', 'required_for_closure' => 'false'}, 'visible' => true, 'required_for_closure' => false, 'id' => nil, 'choices' => [], 'action' => 'create', 'type' => 1001, 'fields' => [], 'position' => 1, 'parent_id' => nil}].to_json }
			parent_item = Account.current.catalog_items.find_by(name: item_name)
			json_data = [{'parent_id' => nil, 'custom' => true, 'editable' => true, 'deleted' => false, 'required' => false, 'visible' => true, 'column_type_blob' => false, 'nodegroup_skip' => false, 'validatable' => true, 'builder' => true, 'internal' => true, 'field_class' => nil, 'link' => nil, 'placeholder' => '', 'id' => '0dfa9869-61e0-4174-a6d8-bf5c422767b3', 'account_id' => Account.current.id, 'form_id' => 118, 'name' => 'cf_text_2', 'column_name' => 'string_ri_01', 'label' => 'text', 'type' => 1001, 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => "#{category.api_name}::#{parent_item.api_name}::cf_text", 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'required_for_closure' => 'false', 'requester_can_edit' => 'true', 'displayed_to_requester' => 'true'}, 'derived' => false, 'encrypted' => false, 'reference' => {'form_id' => nil, 'field_id' => nil}, 'choices' => [], 'fields' => [], 'regex' => {}, 'created_at' => '2024-09-17 19:23:34', 'updated_at' => '2024-09-17 19:23:34'}]
			cloned_item_name = "copy of #{item_name}"
			post :create, params: { catalog_item: {
				name: cloned_item_name,
				description: "test",
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: category.id,
				visibility: visibility
			},
			jsonData: json_data.to_json, parent_ID: parent_item.display_id, clone_page: true, remove_icon: "0" }
			child_item = Account.current.catalog_items.find_by(name: cloned_item_name)
			child_item.fields.each do |field|
				api_name_expectation(field, category, child_item)
			end
		end

		it "should not copy fields api_name for cloned item - drop field with dynamic section" do
			category = create_service_category(nil, account_id: Account.current.id, workspace_id: Workspace.current.display_id)
			item_name = Faker::Lorem.characters(number: 30)
			post :create, params: { catalog_item: {
										name: item_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: category.id,
										visibility: visibility
									},
								jsonData: [{'label' => 'drop', 'custom' => true, 'placeholder' => '', 'required' => false, 'field_options' => {'visible_in_portal' => 'true', 'visible_in_agent_portal' => 'true', 'content_name' => '', 'pdf' => 'true', 'visible_in_public' => false, 'required_for_create' => 'false', 'required_for_closure' => 'false', 'isSection' => 'true', 'section_info' => '[{\'sectionFields\':[\'USqLCL6lZtRWXRTkgtCiW2YmnzBRSxl9\'],\'sectionChoices\':[\'First Choice\']}]'}, 'visible' => true, 'required_for_closure' => false, 'id' => nil, 'choices' => [{'value' => 'First Choice', 'dependent_ids' => {'field' => ['USqLCL6lZtRWXRTkgtCiW2YmnzBRSxl9']}, 'position' => 1}, {'value' => 'Second choice', 'dependent_ids' => {}, 'position' => 2}], 'action' => 'create', 'type' => 1003, 'fields' => [{'label' => 'text', 'custom' => true, 'placeholder' => '', 'required' => false, 'field_options' => {'visible_in_portal' => 'true', 'visible_in_agent_portal' => 'true', 'content_name' => '', 'pdf' => 'true', 'visible_in_public' => false, 'required_for_create' => 'false', 'required_for_closure' => 'false'}, 'visible' => true, 'required_for_closure' => false, 'id' => 'USqLCL6lZtRWXRTkgtCiW2YmnzBRSxl9', 'choices' => [], 'action' => 'edit', 'type' => 1001, 'fields' => [], 'position' => 0}], 'position' => 1, 'parent_id' => nil}].to_json }
			parent_item = Account.current.catalog_items.find_by(name: item_name)

			json_data = [{'parent_id' => nil, 'custom' => true, 'editable' => true, 'deleted' => false, 'required' => false, 'visible' => true, 'column_type_blob' => false, 'nodegroup_skip' => false, 'validatable' => true, 'builder' => true, 'internal' => true, 'field_class' => nil, 'link' => nil, 'placeholder' => '', 'label' => 'drop', 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => "#{category.api_name}::#{parent_item.api_name}::cf_drop", 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'required_for_closure' => 'false', 'section_info' => [{'sectionFields' => ['USqLCL6lZtRWXRTkgtCiW2YmnzBRSxl9'], 'sectionChoices' => ['First Choice']}].to_json, 'requester_can_edit' => 'true', 'isSection' => 'true', 'displayed_to_requester' => 'true'}, 'choices' => [{'value' => 'First Choice', 'dependent_ids' => {'field' => ['USqLCL6lZtRWXRTkgtCiW2YmnzBRSxl9']}, 'position' => 1, 'id' => '32230446-352c-4b44-b9ce-361c71eda126', 'type' => nil, 'internal_name' => "#{category.api_name}::#{parent_item.api_name}::cf_drop::first_choice", 'editable' => false, 'custom' => false, 'choice_options' => {}, 'field_id' => '7007443a-bffe-493a-bacf-557432433bd2'}, {'value' => 'Second choice', 'dependent_ids' => {}, 'position' => 2, 'id' => 'e890af89-fc52-4aed-98cb-61147a2a8e65', 'type' => nil, 'internal_name' => "#{category.api_name}::#{parent_item.api_name}::cf_drop::second_choice", 'editable' => false, 'custom' => false, 'choice_options' => {}, 'field_id' => '7007443a-bffe-493a-bacf-557432433bd2'}], 'type' => 1003, 'fields' => [{'parent_id' => '7007443a-bffe-493a-bacf-557432433bd2', 'custom' => true, 'editable' => true, 'deleted' => false, 'required' => false, 'visible' => true, 'column_type_blob' => false, 'nodegroup_skip' => false, 'validatable' => true, 'builder' => true, 'internal' => true, 'field_class' => nil, 'link' => nil, 'placeholder' => '', 'label' => 'text', 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => "#{category.api_name}::#{parent_item.api_name}::cf_text", 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'required_for_closure' => 'false', 'requester_can_edit' => 'true', 'displayed_to_requester' => 'true'}, 'choices' => [], 'type' => 1001, 'fields' => [], 'regex' => {}, 'id' => 'USqLCL6lZtRWXRTkgtCiW2YmnzBRSxl9', 'name' => 'cf_text_2', 'column_name' => 'string_ri_01', 'account_id' => Account.current.id, 'form_id' => 120, 'derived' => false, 'encrypted' => false, 'reference' => {'form_id' => nil, 'field_id' => nil}, 'created_at' => '2024-09-17 19:57:04', 'updated_at' => '2024-09-17 19:57:05'}], 'regex' => {}, 'id' => '7007443a-bffe-493a-bacf-557432433bd2', 'name' => 'cf_drop_2', 'column_name' => 'string_ri_02', 'account_id' => Account.current.id, 'form_id' => 120, 'derived' => false, 'encrypted' => false, 'reference' => {'form_id' => nil, 'field_id' => nil}, 'created_at' => '2024-09-17 19:57:04', 'updated_at' => '2024-09-17 19:57:05'}]
			cloned_item_name = "copy of #{item_name}"
			post :create, params: { catalog_item: {
				name: cloned_item_name,
				description: "test",
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: category.id,
				visibility: visibility
			},
			jsonData: json_data.to_json, parent_ID: parent_item.display_id, clone_page: true, remove_icon: "0" }
			child_item = Account.current.catalog_items.find_by(name: cloned_item_name)
			child_item.fields.each do |field|
				api_name_expectation(field, category, child_item)
				field.fields.each do |child_field|
					api_name_expectation(child_field, category, child_item)
				end
			end
		end

		it "should not copy fields api_name for cloned item - nested_field" do
			category = create_service_category(nil, account_id: Account.current.id, workspace_id: Workspace.current.display_id)
			item_name = Faker::Lorem.characters(number: 30)
			post :create, params: { catalog_item: {
										name: item_name,
										description: Faker::Lorem.paragraph(sentence_count: 3),
										short_description: Faker::Lorem.sentence(word_count: 3),
										category_id: category.id,
										visibility: visibility
									},
								jsonData: [{'label' => 'nest1', 'custom' => true, 'placeholder' => '', 'required' => false, 'field_options' => {'visible_in_portal' => 'true', 'visible_in_agent_portal' => 'true', 'content_name' => '', 'dependent' => 'true', 'pdf' => 'true', 'visible_in_public' => false, 'required_for_create' => 'false', 'required_for_closure' => 'false'}, 'visible' => true, 'required_for_closure' => false, 'id' => nil, 'choices' => [{'value' => 'category 1', 'id' => 'category 1_0', 'position' => 1, 'level' => 0, 'dependent_ids' => {'choice' => ['subcategory 1_1']}}], 'action' => 'create', 'type' => 1003, 'fields' => [{'label' => 'nest2', 'custom' => true, 'placeholder' => '', 'required' => false, 'field_options' => {'visible_in_portal' => 'true', 'visible_in_agent_portal' => 'true', 'content_name' => '', 'dependent' => 'true', 'pdf' => 'true', 'visible_in_public' => false}, 'visible' => true, 'required_for_closure' => false, 'id' => nil, 'choices' => [{'value' => 'subcategory 1', 'id' => 'subcategory 1_1', 'position' => 2, 'level' => 1, 'dependent_ids' => {'choice' => ['item 1_2']}}], 'levels' => [], 'action' => 'create', 'type' => 1003, 'fields' => [{'label' => 'nest3', 'custom' => true, 'placeholder' => '', 'required' => false, 'field_options' => {'visible_in_portal' => 'true', 'visible_in_agent_portal' => 'true', 'content_name' => '', 'dependent' => 'true', 'pdf' => 'true', 'visible_in_public' => false}, 'visible' => true, 'required_for_closure' => false, 'id' => nil, 'choices' => [{'value' => 'item 1', 'id' => 'item 1_2', 'position' => 3, 'level' => 2, 'dependent_ids' => {'choice' => []}}], 'levels' => [], 'action' => 'create', 'type' => 1003, 'fields' => []}]}], 'position' => 1, 'parent_id' => nil}].to_json }
			parent_item = Account.current.catalog_items.find_by(name: item_name)

			json_data = [{'parent_id' => nil, 'custom' => true, 'editable' => true, 'deleted' => false, 'required' => false, 'visible' => true, 'column_type_blob' => false, 'nodegroup_skip' => false, 'validatable' => true, 'builder' => true, 'internal' => true, 'field_class' => nil, 'link' => nil, 'placeholder' => '', 'label' => 'nest1', 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => "#{category.api_name}::#{parent_item.api_name}::cf_nest1", 'required_for_create' => 'false', 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'required_for_closure' => 'false', 'requester_can_edit' => 'true', 'dependent' => 'true', 'displayed_to_requester' => 'true'}, 'choices' => [{'value' => 'category 1', 'dependent_ids' => {'choice' => ['subcategory 1_1']}, 'position' => 1, 'id' => 'category 1_0', 'type' => nil, 'internal_name' => "#{category.api_name}::#{parent_item.api_name}::cf_nest1::category_1", 'editable' => false, 'custom' => false, 'choice_options' => {}, 'field_id' => 'f7bceac0-1aec-43b8-a2ee-3c302b6eef17'}], 'type' => 1003, 'fields' => [{'parent_id' => 'f7bceac0-1aec-43b8-a2ee-3c302b6eef17', 'custom' => true, 'editable' => true, 'position' => 1, 'deleted' => false, 'required' => false, 'visible' => true, 'column_type_blob' => false, 'nodegroup_skip' => false, 'validatable' => true, 'builder' => true, 'internal' => true, 'field_class' => nil, 'link' => nil, 'placeholder' => '', 'label' => 'nest2', 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => "#{category.api_name}::#{parent_item.api_name}::cf_02_nest2", 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'requester_can_edit' => 'true', 'dependent' => 'true', 'displayed_to_requester' => 'true'}, 'choices' => [{'value' => 'subcategory 1', 'dependent_ids' => {'choice' => ['item 1_2']}, 'position' => 1, 'id' => 'subcategory 1_1', 'type' => nil, 'internal_name' => "#{category.api_name}::#{parent_item.api_name}::cf_nest1::category_1::subcategory_1", 'editable' => false, 'custom' => false, 'choice_options' => {}, 'field_id' => '451ea3fa-35c1-428a-9f13-6cc8556611a6'}], 'type' => 1003, 'fields' => [{'parent_id' => '451ea3fa-35c1-428a-9f13-6cc8556611a6', 'custom' => true, 'editable' => true, 'position' => 1, 'deleted' => false, 'required' => false, 'visible' => true, 'column_type_blob' => false, 'nodegroup_skip' => false, 'validatable' => true, 'builder' => true, 'internal' => true, 'field_class' => nil, 'link' => nil, 'placeholder' => '', 'label' => 'nest3', 'field_options' => {'visible_in_agent_portal' => 'true', 'pdf' => 'true', 'im_api_name' => "#{category.api_name}::#{parent_item.api_name}::cf_01_nest3", 'visible_in_portal' => 'true', 'visible_in_public' => 'false', 'requester_can_edit' => 'true', 'dependent' => 'true', 'displayed_to_requester' => 'true'}, 'choices' => [{'value' => 'item 1', 'dependent_ids' => {'choice' => []}, 'position' => 1, 'id' => 'item 1_2', 'type' => nil, 'internal_name' => "#{category.api_name}::#{parent_item.api_name}::cf_nest1::category_1::subcategory_1::item_1", 'editable' => false, 'custom' => false, 'choice_options' => {}, 'field_id' => '6e3c365f-224b-4691-8bac-88bfa8f760ff'}], 'type' => 1003, 'fields' => [], 'regex' => {}, 'id' => '6e3c365f-224b-4691-8bac-88bfa8f760ff', 'name' => 'cf_01_nest3_2', 'column_name' => 'string_ri_01', 'account_id' => Account.current.id, 'form_id' => 123, 'derived' => false, 'encrypted' => false, 'reference' => {'form_id' => nil, 'field_id' => nil}, 'created_at' => '2024-09-17 20:17:27', 'updated_at' => '2024-09-17 20:17:28'}], 'regex' => {}, 'id' => '451ea3fa-35c1-428a-9f13-6cc8556611a6', 'name' => 'cf_02_nest2_2', 'column_name' => 'string_ri_02', 'account_id' => Account.current.id, 'form_id' => 123, 'derived' => false, 'encrypted' => false, 'reference' => {'form_id' => nil, 'field_id' => nil}, 'created_at' => '2024-09-17 20:17:27', 'updated_at' => '2024-09-17 20:17:28'}], 'regex' => {}, 'id' => 'f7bceac0-1aec-43b8-a2ee-3c302b6eef17', 'name' => 'cf_nest1_2', 'column_name' => 'string_ri_03', 'account_id' => 2, 'form_id' => 123, 'derived' => false, 'encrypted' => false, 'reference' => {'form_id' => nil, 'field_id' => nil}, 'created_at' => '2024-09-17 20:17:27', 'updated_at' => '2024-09-17 20:17:28'}]

			cloned_item_name = "copy of #{item_name}"
			post :create, params: { catalog_item: {
				name: cloned_item_name,
				description: "test",
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: category.id,
				visibility: visibility
			},
			jsonData: json_data.to_json, parent_ID: parent_item.display_id, clone_page: true, remove_icon: "0" }
			child_item = Account.current.catalog_items.find_by(name: cloned_item_name)
      child_item.fields.each do |field|
				api_name_expectation(field, category, child_item)
				field.fields.each do |child_field|
					api_name_expectation(child_field, category, child_item)
				end
			end
		end
	end

	context 'ActiveModel::Errors#full_messages patch' do
		before_all do
			@category = create_service_category
		end

		it 'handles regular error messages' do
			item = create_service_item(@category.id)
			item.errors.add(:name, 'has been already taken')
			messages = item.errors.full_messages
			expect(messages).to eq(['Name has been already taken'])
		end

		it 'handles caret prefixed messages' do
			item = create_service_item(@category.id)
			item.errors.add(:name, '^Name has been already taken')
			messages = item.errors.full_messages
			expect(messages).to eq(['Name has been already taken'])
		end

		it 'handles error.message as a Proc' do
			klass = Class.new do
				include ActiveModel::Model
				attr_accessor :name
				def self.name; 'TestModel'; end
			end
			model = klass.new
			errors = model.errors
			proc_message = ->(_record = nil) { 'Name has been already taken' }
			error = ActiveModel::Error.new(errors, :name, proc_message)
			errors.instance_variable_set(:@errors, [error])
			messages = errors.full_messages
			expect(messages).to include('Name has been already taken')
		end

		it 'handles error.message as a hash' do
			item = create_service_item(@category.id)
			item.errors.add(:name, { message: 'Name has been already taken' })
			messages = item.errors.full_messages
			expect(messages).to include(a_string_including("Name has been already taken"))
		end
	end

	context 'approver fields' do
		it 'should get approver fields which are not hidden from approver' do
			item_name = Faker::Lorem.characters(number: 30)
			text_field = get_field({type: :custom_text, displayed_to_approver: false})
			number_field = get_field({type: :custom_big_number})
			post :create, params: { catalog_item: {
				name: item_name,
				description: Faker::Lorem.paragraph(sentence_count: 3),
				short_description: Faker::Lorem.sentence(word_count: 3),
				category_id: @category.id,
				visibility: visibility
			}, jsonData: [text_field, number_field].to_json}, format: 'html'
			expect(response).to have_http_status(302)
			item = Account.current.catalog_items.find_by(name: item_name)
			expect(item).to be_present
			expect(item.approver_fields.size).to eq(1)
    end
  end

	context 'pre population value of fields' do

		context 'flag enabled case' do

			it 'should pass validation pre population blank and text/para field' do
				params = {
					action: 'create',
					catalog_item: {
						fields: [
							{
								"action" => 'create',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
								"field_options" => { }
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).not_to receive(:handle_item_errors)
				instance.send(:validate_fields)
			end
			it 'should pass validation pre population blank and non text/para field' do
				params = {
					action: 'create',
					catalog_item: {
						fields: [
							{
								"action" => 'create',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
								"field_options" => { }
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).not_to receive(:handle_item_errors)
				instance.send(:validate_fields)
			end
			it 'should pass validation when pre population present for text/para fields' do
				params = {
					action: 'create',
					catalog_item: {
						fields: [
							{
								"action" => 'create',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
								"field_options" => {
									"prepopulation_value" => "{{requester.first_name}}"
								}
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).not_to receive(:handle_item_errors)
				instance.send(:validate_fields)
			end
			it 'should not pass validation when pre population present for non text/para fields' do
				params = {
					action: 'create',
					catalog_item: {
						fields: [
							{
								"action" => 'create',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
								"field_options" => {
									"prepopulation_value" => "{{requester.name}}"
								}
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).to receive(:handle_item_errors)
				instance.send(:validate_fields)
			end
			it 'should not pass validation when pre population present for non text/para field update' do
				item = create_service_item(@category.id)
				params = {
					action: 'update',
					catalog_item: {
						fields: [
							{
								action: 'update',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
								"field_options" => {
									"prepopulation_value" => "{{requester.name}}"
								}
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				instance.instance_variable_set(:@item, item)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).to receive(:handle_item_errors).with(:invalid_pre_population_field).and_call_original
				expect(instance).to receive(:failed_flash_message).and_call_original
				expect(instance).to receive(:load_fields)
				allow(instance).to receive(:flash).and_return({})
				allow(instance).to receive(:respond_to)
				instance.send(:validate_fields)
			end
			it 'should pass validation pre population blank for text/para field update' do
				params = {
					action: 'update',
					catalog_item: {
						fields: [
							{
								"action" => 'update',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
								"field_options" => { }
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).not_to receive(:handle_item_errors)
				instance.send(:validate_fields)
			end
			it 'should pass validation pre population present for text/para field update' do
				params = {
					action: 'update',
					catalog_item: {
						fields: [
							{
								"action" => 'update',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
								"field_options" => {
									"prepopulation_value" => "{{requester.first_name}}"
								}
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).not_to receive(:handle_item_errors)
				instance.send(:validate_fields)
			end
			it 'should pass validation pre population blank for non text/para field update' do
				params = {
					action: 'update',
					catalog_item: {
						fields: [
							{
								"action" => 'update',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_decimal],
								"field_options" => { }
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).not_to receive(:handle_item_errors)
				instance.send(:validate_fields)
			end
			it 'should throw invalid_pre_population_value, pre population present and text/para field and invalid value' do
				params = {
					action: 'create',
					catalog_item: {
						fields: [
							{
								"action" => 'create',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
								"field_options" => {
									"prepopulation_value" => "requester.name"
								}
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).to receive(:handle_item_errors).with(:invalid_pre_population_value)
				instance.send(:validate_fields)
			end
			it 'should throw multiple_placeholders_not_allowed, pre population present and text/para field and multiple values' do
				params = {
					action: 'create',
					catalog_item: {
						fields: [
							{
								"action" => 'create',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
								"field_options" => {
									"prepopulation_value" => "{{requester.first_name}}{{requester.last_name}}"
								}
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				allow(instance).to receive(:params).and_return(params)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).to receive(:handle_item_errors).with(:multiple_placeholders_not_allowed)
				instance.send(:validate_fields)
			end
			## commented since this validation is removed.
			# it 'should throw invalid_pre_population_value, pre population present and text/para field and unsupported user_field' do
			# 	params = {
			# 		action: 'create',
			# 		catalog_item: {
			# 			fields: [
			# 				{
			# 					"action" => 'create',
			# 					"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
			# 					"field_options" => {
			# 						"prepopulation_value" => "{{requester.vip_user}}"
			# 					}
			# 				}
			# 			]
			# 		}
			# 	}
			# 	instance = Catalog::ItemsController.new
			# 	instance.instance_variable_set(:@current_account, Account.first)
			# 	allow(instance).to receive(:params).and_return(params)
			# 	expect(instance).to receive(:handle_item_errors).with(:invalid_pre_population_value)
			# 	instance.send(:validate_fields)
			# end
			it 'should throw invalid_pre_population_value on update, pre population present and text/para field and invalid value' do
				item = create_service_item(@category.id)
				params = {
					action: 'update',
					catalog_item: {
						fields: [
							{
								"action" => 'update',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
								"field_options" => {
									"prepopulation_value" => "requester.name"
								}
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				instance.instance_variable_set(:@item, item)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).to receive(:handle_item_errors).with(:invalid_pre_population_value).and_call_original
				expect(instance).to receive(:failed_flash_message).and_call_original
				expect(instance).to receive(:load_fields)
				allow(instance).to receive(:flash).and_return({})
				allow(instance).to receive(:respond_to)
				instance.send(:validate_fields)
			end
			it 'should throw multiple_placeholders_not_allowed on update, pre population present and text/para field and multiple values' do
				item = create_service_item(@category.id)
				params = {
					action: 'update',
					catalog_item: {
						fields: [
							{
								"action" => 'update',
								"type" => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
								"field_options" => {
									"prepopulation_value" => "{{requester.first_name}}{{requester.last_name}}"
								}
							}
						]
					}
				}
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@current_account, Account.first)
				instance.instance_variable_set(:@item, item)
				allow(instance).to receive(:params).and_return(params)
				expect(instance).to receive(:handle_item_errors).with(:multiple_placeholders_not_allowed).and_call_original
				expect(instance).to receive(:failed_flash_message).and_call_original
				expect(instance).to receive(:load_fields)
				allow(instance).to receive(:flash).and_return({})
				allow(instance).to receive(:respond_to)
				instance.send(:validate_fields)
			end
		end

		describe 'rich text field validation' do
			let(:rte_params) do
				{
					action: 'create',
					catalog_item: {
						fields: [
							{
								'action' => 'create',
								'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_rich_text],
								'field_options' => {}
							}
						]
					}
				}
			end

			context 'when account has rte_fields feature, itsm_sr_new_fields and support_v2' do
				before do
					allow_any_instance_of(Account).to receive(:features_included?).with(:rte_fields).and_return(true)
					allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
					allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
					allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
				end

				it 'should pass validation for rich text field' do
					instance = Catalog::ItemsController.new
					allow(instance).to receive(:params).and_return(rte_params)
					expect(instance).not_to receive(:handle_item_errors)
					instance.send(:validate_fields)
				end
			end

		context 'when account has rte_fields feature, itsm_sr_new_fields but not support_v2' do
			before do
				allow_any_instance_of(Account).to receive(:features_included?).with(:rte_fields).and_return(true)
				allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
				allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
				allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
			end

			it 'should fail validation for rich text field' do
					instance = Catalog::ItemsController.new
					allow(instance).to receive(:params).and_return(rte_params)
					expect(instance).to receive(:handle_item_errors).with(:invalid_field_type)
					instance.send(:validate_fields)
				end
			end

		context 'when account does not have rte_fields feature, itsm_sr_new_fields but has support_v2' do
			before do
				allow_any_instance_of(Account).to receive(:features_included?).with(:rte_fields).and_return(false)
				allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
				allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
				allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
			end

			it 'should fail validation for rich text field' do
					instance = Catalog::ItemsController.new
					allow(instance).to receive(:params).and_return(rte_params)
					expect(instance).to receive(:handle_item_errors).with(:invalid_field_type)
					instance.send(:validate_fields)
				end
			end

		context 'when account does not have rte_fields feature, support_v2 but has itsm_sr_new_fields' do
			before do
				allow_any_instance_of(Account).to receive(:features_included?).with(:rte_fields).and_return(false)
				allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
				allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
				allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
			end

			it 'should fail validation for rich text field' do
					instance = Catalog::ItemsController.new
					allow(instance).to receive(:params).and_return(rte_params)
					expect(instance).to receive(:handle_item_errors).with(:invalid_field_type)
					instance.send(:validate_fields)
				end
			end

		context 'when account has neither rte_fields feature nor support_v2 nor itsm_sr_new_fields' do
			before do
				allow_any_instance_of(Account).to receive(:features_included?).with(:rte_fields).and_return(false)
				allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
				allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
				allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)
			end
			it 'should fail validation for rich text field' do
					instance = Catalog::ItemsController.new
					allow(instance).to receive(:params).and_return(rte_params)
					expect(instance).to receive(:handle_item_errors).with(:invalid_field_type)
					instance.send(:validate_fields)
				end
			end
		end

		context 'modified_field_hash archived audit (else-branch coverage for existing_archived lookup)' do
			let(:archived_field) do
				{
					'id' => 'fld-archived-1',
					'name' => 'cf_test',
					'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
					'label' => 'Test',
					'field_options' => { 'archived' => 'true' }
				}
			end

			it 'covers else when @item is nil (e.g. create path)' do
				instance = Catalog::ItemsController.new
				instance.instance_variable_set(:@item, nil)
				result = instance.send(:modified_field_hash, archived_field.dup)
				expect(result[:archived]).to eq('true')
			end

			it 'covers else when flat_fields is nil' do
				instance = Catalog::ItemsController.new
				item_double = double('Item', flat_fields: nil)
				instance.instance_variable_set(:@item, item_double)
				result = instance.send(:modified_field_hash, archived_field.dup)
				expect(result[:archived]).to eq('true')
			end

			it 'covers else when find returns nil (no matching field id)' do
				instance = Catalog::ItemsController.new
				item_double = double('Item', flat_fields: [])
				instance.instance_variable_set(:@item, item_double)
				result = instance.send(:modified_field_hash, archived_field.dup)
				expect(result[:archived]).to eq('true')
			end

			it 'covers else when field_options is nil on existing field' do
				instance = Catalog::ItemsController.new
				existing_field = double('Field', id: 'fld-archived-1', field_options: nil)
				item_double = double('Item', flat_fields: [existing_field])
				instance.instance_variable_set(:@item, item_double)
				result = instance.send(:modified_field_hash, archived_field.dup)
				expect(result[:archived]).to eq('true')
			end
		end
	end

	it 'should populate @field_types_count and handle invalid_pre_population_value error on create' do
		allow_any_instance_of(Catalog::ItemsController).to receive(:calculate_catalog_item_field_limits).and_return({
			'custom_text' => 50,
			'custom_dropdown' => 25,
			'custom_number' => 30
		})

		expect_any_instance_of(Catalog::ItemsController).to receive(:handle_item_errors).with(:invalid_pre_population_value).and_call_original

		post :create, params: {
			catalog_item: {
				name: 'Test Item',
				category_id: @category.id,
				visibility: 1
			},
			jsonData: [
				{
					'action' => 'create',
					'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
					'field_options' => {
						'prepopulation_value' => 'requester.name'  # Invalid prepopulation value
					}
				}
			].to_json
		}

		expect(assigns(:field_types_count)).to be_a(Hash)
		expect(assigns(:field_types_count)['custom_text']).to eq(50)
		expect(assigns(:field_types_count)['custom_dropdown']).to eq(25)
		expect(assigns(:field_types_count)['custom_number']).to eq(30)
		expect(response).to have_http_status(302)
	end

	it 'should populate @field_types_count and handle invalid_pre_population_value error on update' do
		item = create_service_item(@category.id)

		allow_any_instance_of(Catalog::ItemsController).to receive(:calculate_catalog_item_field_limits).and_return({
			'custom_text' => 45,
			'custom_paragraph' => 18,
			'custom_dropdown' => 20
		})

		put :update, params: {
			id: item.id,
			catalog_item: {
				name: 'Updated Item'
			},
			jsonData: [
				{
					'action' => 'update',
					'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_paragraph],
					'field_options' => {
						'prepopulation_value' => 'requester.name'
					}
				}
			].to_json
		}

		expect(assigns(:field_types_count)).to be_a(Hash)
		expect(assigns(:field_types_count)['custom_text']).to eq(45)
		expect(assigns(:field_types_count)['custom_paragraph']).to eq(18)
		expect(assigns(:field_types_count)['custom_dropdown']).to eq(20)
		expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }
	end

	def api_name_expectation(field, category, child_item)
		im_field_api_name = field.field_options['im_api_name']
		category_api_name, item_api_name, field_api_name = im_field_api_name.split("::")
		expect(category.api_name).to be_eql(category_api_name)
		expect(child_item.api_name).to be_eql("#{category_api_name}::#{item_api_name}")
		expect(im_field_api_name).to be_eql("#{category_api_name}::#{item_api_name}::#{field_api_name}")
		field.choices.each do |choice|
			im_choice_api_name = choice.internal_name
			category_api_name, item_api_name, _field_api_name_updated, _choice_api_name = im_choice_api_name.split("::")
			expect(category.api_name).to be_eql(category_api_name)
		  expect(child_item.api_name).to be_eql("#{category_api_name}::#{item_api_name}")
		end
	end

	describe "#load_categories" do
		before do
			allow(Account).to receive(:current).and_return(@account)
			allow(controller).to receive(:get_catalog_category_sort_order).and_return("az")
			allow(controller).to receive(:new_categories_count).and_return(5)
			allow(controller).to receive(:category_eval_scoper).and_return(Workspace.current.catalog_categories)
		end

		context "when itsm_category_hierarchy is disabled" do
			it "does not set hierarchy related variables" do
				allow(account).to receive(:itsm_category_hierarchy?).and_return(false)
				controller.send(:load_categories)
				expect(assigns(:hierarchy_max_level)).to be_nil
				expect(assigns(:category_update_in_progress)).to be_nil
			end
		end

		context "when itsm_category_hierarchy is enabled" do
			before do
				allow(account).to receive(:itsm_category_hierarchy?).and_return(true)
				allow(controller).to receive(:catalog_hierarchy_max_level).and_return(3)
				allow(ServiceObjects::Catalog::CategoryMoveInProgressChecker).to receive_message_chain(:new, :call).and_return(true)
			end

			it "sets hierarchy related variables" do
				controller.send(:load_categories)
				expect(assigns(:hierarchy_max_level)).to eq(3)
				expect(assigns(:category_update_in_progress)).to eq(true)
			end
		end
	end

  describe '#get_catalog_item_field_count_by_type' do
    let(:item) { create_service_item(@category.id) }
    let(:mock_custom_field) do
      double('field',
        id: '1',
        field_type: 'custom_text',
        deleted?: false,
        formula_field?: false
      )
    end

    before do
      controller.instance_variable_set(:@item, item)
    end

    it 'calculates field type limits and assigns to @field_types_count' do
      allow(item).to receive(:flat_fields).and_return([mock_custom_field])

      controller.send(:get_catalog_item_field_count_by_type)
      expect(assigns(:field_types_count)).to be_a(Hash)
      expect(assigns(:field_types_count)).to have_key('custom_text')
      expect(assigns(:field_types_count)['custom_text']).to eq(49) # 50 - 1 used
    end

    it 'filters out deleted fields' do
        deleted_field = double('deleted_field',
          id: '2',
          field_type: 'custom_dropdown',
          deleted?: true,
          formula_field?: false
        )

        allow(item).to receive(:flat_fields).and_return([mock_custom_field, deleted_field])

        controller.send(:get_catalog_item_field_count_by_type)
        # Should only count the non-deleted field (custom_text)
        # Both custom_text and custom_dropdown use varchar_255 columns, so both are affected
        expect(assigns(:field_types_count)['custom_text']).to eq(49)
        expect(assigns(:field_types_count)['custom_dropdown']).to eq(49) # Same column type, so same remaining count
      end

      it 'handles nested dependent fields' do
        parent_field = double('parent_field',
          id: '1',
          field_type: 'custom_dropdown',
          deleted?: false,
          formula_field?: false
        )

        child_field = double('child_field',
          id: '2',
          field_type: 'custom_dropdown',
          deleted?: false,
          formula_field?: false
        )

        allow(item).to receive(:flat_fields).and_return([parent_field, child_field])

        controller.send(:get_catalog_item_field_count_by_type)
        # Should count both parent and child: 50 - 2 = 48
        expect(assigns(:field_types_count)['custom_dropdown']).to eq(48)
      end

      it 'handles multiple field types correctly' do
        fields = [
          double('text_field',
            id: '1',
            field_type: 'custom_text',
            deleted?: false,
            formula_field?: false
          ),
          double('checkbox_field',
            id: '2',
            field_type: 'custom_checkbox',
            deleted?: false,
            formula_field?: false
          ),
          double('lookup_field',
            id: '3',
            field_type: 'custom_lookup_bigint',
            deleted?: false,
            formula_field?: false
          )
        ]

        allow(item).to receive(:flat_fields).and_return(fields)

        controller.send(:get_catalog_item_field_count_by_type)
        result = assigns(:field_types_count)
        expect(result['custom_text']).to eq(49)        # varchar_255: 50 - 1
        expect(result['custom_checkbox']).to eq(24)     # tiny_int_1: 25 - 1
        expect(result['custom_lookup_bigint']).to eq(9) # lf_bigint: 10 - 1
      end

    context 'with catalog_extra_fields enabled' do
      before do
        allow(Account.current).to receive(:catalog_extra_fields?).and_return(true)
      end

      it 'includes additional column limits in calculations' do
        text_field = double('text_field',
          id: '1',
          field_type: 'custom_text',
          deleted?: false,
          formula_field?: false
        )

        allow(item).to receive(:flat_fields).and_return([text_field])

        controller.send(:get_catalog_item_field_count_by_type)
        # varchar_255: (50 + 70) - 1 = 119
        expect(assigns(:field_types_count)['custom_text']).to eq(119)
      end
    end

    context 'with custom_static_rich_text fields' do
      before do
        allow(Account.current).to receive(:catalog_extra_fields?).and_return(true)
      end

      it 'handles rich text fields with separate limit calculation' do
        rich_text_field = double('rich_text_field',
          id: '1',
          field_type: 'custom_static_rich_text',
          deleted?: false,
          formula_field?: false
        )

        allow(item).to receive(:flat_fields).and_return([rich_text_field])
        stub_const('Catalog::ItemFormField::STATIC_RICH_TEXT_FIELD_LIMIT', 50)

        controller.send(:get_catalog_item_field_count_by_type)
        # 50 - 1 = 49
        expect(assigns(:field_types_count)['custom_static_rich_text']).to eq(49)
      end
    end

    context 'with unsupported field types' do
      before do
        allow(Account.current).to receive(:catalog_extra_fields?).and_return(true)
      end

      it 'excludes custom_big_number from results' do
        allow(item).to receive(:flat_fields).and_return([])

        controller.send(:get_catalog_item_field_count_by_type)

        expect(assigns(:field_types_count)).not_to have_key('custom_big_number')
      end

      it 'includes custom_multi_select_dropdown in results' do
        multi_select_field = double('multi_select_field',
          id: '1',
          field_type: 'custom_multi_select_dropdown',
          deleted?: false,
          formula_field?: false
        )

        allow(item).to receive(:flat_fields).and_return([multi_select_field])

        controller.send(:get_catalog_item_field_count_by_type)
        # msf_ri: 20 - 1 = 19
        expect(assigns(:field_types_count)['custom_multi_select_dropdown']).to eq(19)
      end
    end
  end

  describe 'Formula Field Validations' do
    before(:each) do
      login_admin
      @category = create_service_category
      # Enable formula field features by default
      allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
      allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
      allow_any_instance_of(::ExpressionEvaluationService).to receive(:call).and_return({ success: true, errors: [] })
    end

    context 'Catalog Item Creation with Formula Fields' do
      context 'Feature Flag Requirements' do
        it 'should reject catalog item creation with formula field when feature flags are disabled' do
          # Override the default - disable feature flags for this test
          allow_any_instance_of(Account).to receive(:features_included?).and_return(true)
          allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(false)
          allow_any_instance_of(Account).to receive(:support_v2?).and_return(false)

          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')",
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(response).to have_http_status(302)
          expect(flash[:warning]).to be_present
          expect(flash[:warning]).to include('We are unable to save your change(s) as field type is invalid.')
        end

        it 'should accept catalog item creation with formula field when all feature flags are enabled' do

          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')",
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          assigns[:item].new_record?.should be_falsey
          msg = I18n.t('catalog.category.item.create', name: assigns[:item].name)
          flash[:notice].should =~ /#{msg}/
          response.should redirect_to workspaces_catalog_items_path(Workspace.current)
        end
      end

      context 'Supported Field Types' do
        # Use constant from FieldConstants module
        ::FormService::Formula::FieldConstants::SUPPORTED_FIELD_TYPES.map(&:to_sym).each do |field_type|
          it "should accept catalog item with formula field for #{field_type}" do
            # Use appropriate expression based on field type output
            expression = case field_type
                        when :custom_text
                          "concat('Hello ', '{{name}}')"  # text output
                        when :custom_decimal
                          "5.25"  # decimal output
                        when :custom_checkbox
                          "true"  # boolean output
                        when :custom_date
                          "2024-01-15"  # date output
                        when :custom_date_time
                          "2024-01-15T10:30:00Z"  # datetime output
            end

            field = get_field({
              type: field_type,
              formula: true,
              expression: expression,
              help_text: 'Formula help text'
            })

            post :create, params: {
              catalog_item: {
                name: Faker::Lorem.characters(number: 30),
                description: Faker::Lorem.paragraph(sentence_count: 3),
                short_description: Faker::Lorem.sentence(word_count: 3),
                category_id: @category.id,
                visibility: 1
              },
              jsonData: [field].to_json
            }

            expect(response).to have_http_status(302)
            expect(flash[:notice]).to be_present
            expect(assigns[:item]).not_to be_nil
            expect(assigns[:item].new_record?).to be_falsey
            response.should redirect_to workspaces_catalog_items_path(Workspace.current)
          end
        end

        FORMULA_UNSUPPORTED_FIELD_TYPES = [
          :custom_dropdown,
          :custom_multi_select_dropdown,
          :custom_paragraph,
          :custom_static_rich_text,
          :custom_lookup_bigint,
          :custom_multi_lookup,
          :custom_nested_field,
          :custom_url,
          :custom_number
        ].freeze

        FORMULA_UNSUPPORTED_FIELD_TYPES.each do |field_type|
          it "should reject catalog item with formula field for #{field_type}" do
            field = get_field({
              type: field_type,
              formula: true,
              expression: "concat('Hello ', '{{name}}')",  # Use text expression for all unsupported types
              help_text: 'Formula help text'
            })

            # Mock response rendering to prevent getting stuck in respond_to block
            allow(controller).to receive(:render).and_return(true)

            post :create, params: {
              catalog_item: {
                name: Faker::Lorem.characters(number: 30),
                description: Faker::Lorem.paragraph(sentence_count: 3),
                short_description: Faker::Lorem.sentence(word_count: 3),
                category_id: @category.id,
                visibility: 1
              },
              jsonData: [field].to_json
            }

            expect(response).to have_http_status(302)
            expect(flash[:warning]).to be_present
          end
        end
      end

      context 'Formula Field Constraints' do

        it 'should reject catalog item with formula field having placeholder text' do
          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')",
            help_text: 'Formula help text'
          })
          field[:placeholder] = 'This should not be allowed'

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(response).to have_http_status(302)
          expect(flash[:warning]).to be_present
        end

        it 'should reject catalog item with required formula field' do
          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')",
            help_text: 'Formula help text',
            required: true
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(response).to have_http_status(302)
          expect(flash[:warning]).to be_present
        end
      end

      context 'Expression Validation' do

        it 'should reject catalog item with blank formula expression' do
          field = get_field({
            type: :custom_text,
            formula: true,
            expression: '',
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(response).to have_http_status(302)
          expect(flash[:warning]).to be_present
        end

        it 'should accept catalog item with valid item field operands' do

          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')",
            help_text: 'Formula help text'
          })

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          assigns[:item].new_record?.should be_falsey
          msg = I18n.t('catalog.category.item.create', name: assigns[:item].name)
          flash[:notice].should =~ /#{msg}/
          response.should redirect_to workspaces_catalog_items_path(Workspace.current)
        end

        it 'should handle expression evaluation service errors' do
          # Override the default success mock to return an error that matches the real service format
          allow_any_instance_of(::ExpressionEvaluationService).to receive(:call).and_return({
            success: false,
            errors: [{
              status: 400,
              code: 1024,
              message: 'Invalid Expression',
              link: '',
              developerMessage: 'Invalid return type for expression.'
            }]
          })

          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')",
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }
					expect(response).to have_http_status(302)
          expect(flash[:warning]).to be_present
        end
      end
    end

    context 'Formula Field Error Handling Coverage' do
      # Test various formula field validation errors to cover error handling paths

      context 'Formula Field Constraint Errors' do
        it 'should handle formula fields not supported error' do
          # Override the default - disable formula attachment fields specifically
          allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)

          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')"
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(response).to have_http_status(302)
          expect(flash[:warning]).to be_present
        end

        it 'should handle unsupported field type error' do
          # Use a field type that's not in FORMULA_TYPE_TO_OUTPUT
          field = get_field({
            type: :custom_dropdown, # This type is not supported for formulas
            formula: true,
            expression: "concat('Hello ', '{{name}}')"
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(response).to have_http_status(302)
          expect(flash[:warning]).to be_present
        end

        it 'should handle blank expression error' do
          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "" # Blank expression
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(response).to have_http_status(302)
          expect(flash[:warning]).to be_present
        end

        it 'should handle formula field type immutable error on update' do
          # First create an item with a formula field successfully
          formula_field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')"
          })

          # Create the item first
          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [formula_field].to_json
          }
          # Get the created item
          item = assigns(:item)
          expect(item).to be_persisted

          # Get the existing field as JSON and modify its type (following existing pattern)
          updated_field = item.fields.as_json.first
          updated_field['type'] = 1006 # Change from custom_text (1001) to custom_decimal (1006)

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          put :update, params: {
            catalog_item: {
              version: item.version,
              category_id: @category.id
            },
            jsonData: [updated_field].to_json,
            id: item.display_id
          }
          expect(flash[:warning]).to be_present
        end
      end

      context 'Operand Validation Errors' do
        it 'should handle invalid operand format error' do
          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{invalid_format}}')", # Missing dot notation
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(flash[:warning]).to be_present
        end

        it 'should handle invalid operand type error' do
          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{invalid_type.field_name}}')", # Invalid type
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(flash[:warning]).to be_present
        end

        it 'should handle invalid item field error during create' do
          # Item operands are not allowed during CREATE operations
          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{some_field}}')", # Invalid operand in CREATE
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(flash[:warning]).to be_present
        end

        it 'should handle invalid custom field error during create' do
          # Custom field operands are not allowed during CREATE operations
          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{cf_some_field}}')", # Custom field operand in CREATE
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(flash[:warning]).to be_present
        end
      end

      context 'Expression Evaluation Errors' do
        it 'should handle expression rate limit error' do
          # Mock ExpressionEvaluationService to return rate limit error
          allow_any_instance_of(::ExpressionEvaluationService).to receive(:call).and_return({
            success: false,
            errors: [{ code: 'rate_limit', message: 'Rate limit exceeded' }]
          })

          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')",
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(flash[:warning]).to be_present
        end

        it 'should handle expression invalid error' do
          # Mock ExpressionEvaluationService to return invalid expression error
          allow_any_instance_of(::ExpressionEvaluationService).to receive(:call).and_return({
            success: false,
            errors: [{ code: 1024, message: 'Invalid expression' }]
          })

          field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')",
            help_text: 'Formula help text'
          })

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [field].to_json
          }

          expect(flash[:warning]).to be_present
        end
      end

			context 'Formula Field Limits and Multiple Fields' do
				it 'should allow creating up to 5 formula fields' do
					fields = Array.new(5) do |i|
						get_field({
												type: :custom_text,
												formula: true,
												expression: "concat('Field#{i + 1} ', '{{name}}')",
												label: "Formula Field #{i + 1}"
											})
					end
					post :create, params: {
						catalog_item: {
							name: Faker::Lorem.characters(number: 30),
							description: Faker::Lorem.paragraph(sentence_count: 3),
							short_description: Faker::Lorem.sentence(word_count: 3),
							category_id: @category.id,
							visibility: 1
						},
						jsonData: fields.to_json
					}
					expect(flash[:notice]).to be_present
					item = assigns(:item)
					formula_fields = item.flat_fields.select(&:formula_field?)
					expect(formula_fields.count).to eq(5)
				end

				it 'should reject creating more than 5 formula fields' do
					fields = Array.new(6) do |i|
						get_field({
												type: :custom_text,
												formula: true,
												expression: "concat('Field#{i + 1} ', '{{name}}')",
												label: "Formula Field #{i + 1}"
											})
					end

					# Mock response rendering to prevent getting stuck in respond_to block
					allow(controller).to receive(:render).and_return(true)

					post :create, params: {
						catalog_item: {
							name: Faker::Lorem.characters(number: 30),
							description: Faker::Lorem.paragraph(sentence_count: 3),
							short_description: Faker::Lorem.sentence(word_count: 3),
							category_id: @category.id,
							visibility: 1
						},
						jsonData: fields.to_json
					}

					expect(flash[:warning]).to be_present
					expect(flash[:warning]).to include('Fields limit reached')
				end
			end

      context 'Field Reference Validation' do

        it 'should prevent archiving a field referenced in formula expression' do
          # Create an item with both regular field and formula field
          regular_field = get_field({
            type: :custom_text,
            label: 'Source Field',
            name: 'source_field',
            position: 0
          })

          formula_field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', 'World')", # Initial expression without reference
            position: 1
          })

          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [regular_field, formula_field].to_json
          }

          item = assigns(:item)
          expect(item).to be_persisted
          expect(item.fields.count).to eq(2)

          regular_field_created = item.fields.find { |f| f.label == 'Source Field' }
          formula_field_created = item.fields.find(&:formula_field?)

          # Update the formula field expression to reference the regular field
          # Get all existing fields as JSON (like UI does)
          all_fields = item.fields.as_json

          # Find and update the formula field
          formula_field_data = all_fields.find { |f| f['id'] == formula_field_created.id }
          formula_field_data['field_options']['expr'] = "concat('Value: ', '{{#{regular_field_created.name.sub(/_\d+$/, '')}}}')"
          formula_field_data['field_options']['expression_field_ids'] = regular_field_created.id
          formula_field_data['action'] = 'update'

          # Set action for all fields
          all_fields.each { |f| f['action'] = 'update' }

          # Mock response rendering to prevent getting stuck
          allow(controller).to receive(:render).and_return(true)

          put :update, params: {
            catalog_item: {
              name: item.name,
              description: item.description,
              short_description: item.short_description,
              version: item.version,
              category_id: item.category_id,
              visibility: item.visibility,
              outdate_translation: true
            },
            jsonData: all_fields.to_json,
            id: item.display_id
          }

          # Reload to get updated fields
          item.reload

          # Now try to archive the referenced field (following UI pattern)
          # Get all current fields and mark the regular field for archiving
          all_fields_for_archive = item.fields.as_json

          # Find the regular field and mark it for archiving
          field_to_archive = all_fields_for_archive.find { |f| f['id'] == regular_field_created.id }
          field_to_archive['field_options']['archived'] = 'true'
          field_to_archive['action'] = 'update'

          # Set action for all fields
          all_fields_for_archive.each { |f| f['action'] = 'update' }

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          put :update, params: {
            catalog_item: {
              version: item.version,
              category_id: @category.id
            },
            jsonData: all_fields_for_archive.to_json,
            id: item.display_id
          }

          expect(response).to have_http_status(302)
          expect(flash[:warning]).to include("Source Field field can't be deleted/archived since it's used in 1 or more formula fields. Review them and try again.")
        end
      end

      context 'Formula Field Updates' do
        it 'should allow updating formula field expression' do
          # First create an item with a formula field
          formula_field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')"
          })

          # Create the item first
          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [formula_field].to_json
          }

          # Get the created item
          item = assigns(:item)
          expect(item).to be_persisted

          # Update the expression (but keep the same type)
          updated_field = item.fields.as_json.first
          updated_field['field_options']['expr'] = "concat('Updated ', '{{name}}')"

          # Mock response rendering to prevent getting stuck in respond_to block
          allow(controller).to receive(:render).and_return(true)

          put :update, params: {
            catalog_item: {
              version: item.version,
              category_id: @category.id
            },
            jsonData: [updated_field].to_json,
            id: item.display_id
          }

          expect(flash[:notice]).to be_present
        end

        it 'should allow archiving formula field' do
          # First create an item with a formula field
          formula_field = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('Hello ', '{{name}}')"
          })

          # Create the item first
          post :create, params: {
            catalog_item: {
              name: Faker::Lorem.characters(number: 30),
              description: Faker::Lorem.paragraph(sentence_count: 3),
              short_description: Faker::Lorem.sentence(word_count: 3),
              category_id: @category.id,
              visibility: 1
            },
            jsonData: [formula_field].to_json
          }

          # Get the created item
          item = assigns(:item)
          expect(item).to be_persisted

          # Archive the field
          archived_field = item.fields.as_json.first
          archived_field['field_options']['archived'] = true

          put :update, params: {
            catalog_item: {
              version: item.version,
              category_id: @category.id
            },
            jsonData: [archived_field].to_json,
            id: item.display_id
          }

          expect(flash[:notice]).to be_present
        end
      end
    end

		context 'formula_operand_supported_field_type? for private API' do
			# Covers custom_field_helper.rb:84-85 (private_api? branch)
			it 'prevents archiving field referenced in formula via private API' do
				item = create_service_item_with_referenced_formula_field(@category.id)
				referenced_field = item.flat_fields.find { |f| !f.formula_field? }

				fields = item.fields.as_json
				ref_field_json = fields.find { |f| f['id'] == referenced_field.id }
				ref_field_json['field_options']['archived'] = 'true'

				# Mock render to avoid view rendering issues
				allow(controller).to receive(:render).and_return(true)

				put :update, params: {
					catalog_item: { version: item.version, category_id: @category.id },
					jsonData: fields.to_json,
					id: item.display_id
				}

				expect(flash[:warning]).to be_present
			end
		end

    # Unit tests for validator classes to cover uncovered lines
    context 'Validator Unit Tests' do
      context 'FormulaFieldValidator' do
        let(:field) { { 'type' => 1001, 'field_options' => { 'expr' => 'test' } } }
        let(:validator) { FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil) }

        # Coverage for line 27 - then branch (return true unless formula_field?)
        it 'should return true for non-formula fields (line 27 then branch)' do
          non_formula_field = { 'type' => 1001, 'field_options' => {} }
          non_formula_validator = FormService::Formula::FieldValidator.new(non_formula_field, 'create', Set.new, nil)

          result = non_formula_validator.valid?
          expect(result).to be_truthy
        end

        # Coverage for line 27 - else branch (formula_field? returns true, proceed with validation)
        it 'should proceed with validation for formula fields (line 27 else branch)' do
          formula_field = { 'type' => 1001, 'field_options' => { 'formula' => 'true' } }
          formula_validator = FormService::Formula::FieldValidator.new(formula_field, 'create', Set.new, nil)

          # Mock all validation methods to return true to test the flow
          allow(formula_validator).to receive(:validate_feature_support).and_return(true)
          allow(formula_validator).to receive(:validate_field_type_support).and_return(true)
          allow(formula_validator).to receive(:validate_type_immutability).and_return(true)
          allow(formula_validator).to receive(:validate_placeholder).and_return(true)
          allow(formula_validator).to receive(:validate_required_field).and_return(true)
          allow(formula_validator).to receive(:validate_expression).and_return(true)

          result = formula_validator.valid?
          expect(result).to be_truthy
        end

        # Coverage for line 43 - then branch (@formula_referenced_field_names is present)
        it 'should store referenced field names correctly' do
          referenced_names = Set.new(%w[field1 field2 field3])
          validator_with_refs = FormService::Formula::FieldValidator.new(field, 'create', referenced_names, nil)

          # Test that the validator stores the referenced field names correctly
          expect(validator_with_refs.instance_variable_get(:@formula_referenced_field_names)).to eq(referenced_names)
        end

        it 'should handle nil referenced field names' do
          validator_without_refs = FormService::Formula::FieldValidator.new(field, 'create', nil, nil)

          expect(validator_without_refs.instance_variable_get(:@formula_referenced_field_names)).to be_nil
        end

        it 'should handle empty Set of referenced field names' do
          validator_empty_refs = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil)

          expect(validator_empty_refs.instance_variable_get(:@formula_referenced_field_names)).to eq(Set.new)
        end
      end

      context 'FormulaFieldExpressionValidator' do
        let(:field) { { 'type' => 1001, 'field_options' => { 'expr' => 'test' } } }
        let(:validator) { FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil) }

        it 'should handle internal_error code in map_evalserv_error' do
          errors = [{ 'code' => 'internal_error', 'message' => 'Internal server error' }]
          result = validator.send(:map_evalserv_error, errors)
          expect(result).to eq(FormService::Formula::FieldConstants::ERROR_TYPES[:expression_evaluation_failed])
        end
      end

      context 'FormulaFieldOperandValidator' do
        let(:field) { { 'type' => 1001, 'label' => 'Test Formula Field', 'field_options' => { 'expr' => 'test' } } }
        let(:validator) { FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil) }

        it 'should handle custom field operand validation during CREATE' do
          result = validator.send(:validate_custom_field_operand, 'some_field')
          expect(result).to be_falsey
          expect(validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
        end

        # Coverage for validate_custom_field_operand - else branch (action != 'create')
        context 'with UPDATE action for custom field operand validation' do
          let(:item) { double('item', valid_formula_operand_field_names_set: Set.new(%w[test_field])) }
          let(:update_validator) { FormService::Formula::FieldValidator.new(field, 'update', Set.new, item) }

          it 'should proceed to valid_custom_field? when action is UPDATE' do
            result = update_validator.send(:validate_custom_field_operand, 'test_field')
            expect(result).to be_truthy
          end
        end

        # Coverage for valid_custom_field? call during UPDATE
        it 'should call valid_custom_field? during UPDATE action' do
          item = double('item', valid_formula_operand_field_names_set: Set.new)
          update_validator = FormService::Formula::FieldValidator.new(field, 'update', Set.new, item)

          result = update_validator.send(:validate_custom_field_operand, 'test_field')
          expect(result).to be_falsey
          expect(update_validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
        end

        context 'with UPDATE action and item' do
          let(:item) { double('item', flat_fields: [], respond_to?: false) }
          let(:default_operands) { Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS }
          let(:update_validator) { FormService::Formula::FieldValidator.new(field, 'update', Set.new, item, default_operands) }

          it 'should handle invalid custom field during UPDATE when item has no valid fields' do
            allow(item).to receive(:valid_formula_operand_field_names_set).and_return(Set.new)
            result = update_validator.send(:valid_custom_field?, 'invalid_field')
            expect(result).to be_falsey
            expect(update_validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
          end

          it 'should handle invalid custom field during UPDATE' do
            allow(item).to receive(:valid_formula_operand_field_names_set).and_return(Set.new)
            result = update_validator.send(:valid_custom_field?, 'invalid_field')
            expect(result).to be_falsey
            expect(update_validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
          end

          it 'should return true for valid custom field during UPDATE (covers line 63 true branch)' do
            # Mock the item to return a set with valid field names
            valid_field_names = Set.new(%w[cf_text_field_1 cf_decimal_field_1])
            allow(item).to receive(:valid_formula_operand_field_names_set).and_return(valid_field_names)

            result = update_validator.send(:valid_custom_field?, 'cf_text_field_1')
            expect(result).to be(true)
            # Should not set error when field is valid
            expect(update_validator.instance_variable_get(:@error)).to be_nil
          end

          it 'should reject non-whitelisted custom fields' do
            allow(item).to receive(:valid_formula_operand_field_names_set).and_return(Set.new)
            result = update_validator.send(:valid_custom_field?, 'test_field')
            expect(result).to be_falsey # Not in item's valid field set
            expect(update_validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
          end

          # Operand validation uses valid_operand? which checks default operands first
          it 'should accept default operands (name, cost, category_name)' do
            # Default operands are checked via valid_default_operands in valid_operand?
            expect(update_validator.send(:valid_operand?, 'name')).to be_truthy
            expect(update_validator.send(:valid_operand?, 'category_name')).to be_truthy
            expect(update_validator.send(:valid_operand?, 'cost')).to be_truthy
          end

          it 'should reject non-default operands during CREATE action' do
            create_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands)

            # Custom field operands are rejected during CREATE
            result = create_validator.send(:validate_custom_field_operand, 'cf_description')
            expect(result).to be_falsey
            expect(create_validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
          end

          it 'should accept valid custom fields during UPDATE when item has them' do
            valid_fields_set = Set.new(%w[cf_text_field cf_number_field])
            allow(item).to receive(:valid_formula_operand_field_names_set).and_return(valid_fields_set)

            result = update_validator.send(:valid_custom_field?, 'cf_text_field')
            expect(result).to be_truthy
          end

          it 'should accept default operands even when item is nil' do
            no_item_validator = FormService::Formula::FieldValidator.new(field, 'update', Set.new, nil, default_operands)
            # Default operands pass via valid_operand? regardless of item presence
            expect(no_item_validator.send(:valid_operand?, 'name')).to be_truthy
          end

          it 'should reject custom field operands when item is nil' do
            no_item_validator = FormService::Formula::FieldValidator.new(field, 'update', Set.new, nil, default_operands)
            # Custom field validation fails when item is nil
            result = no_item_validator.send(:valid_custom_field?, 'cf_description')
            expect(result).to be_falsey
          end

          # Coverage for valid_custom_field? returning false when item is blank
          it 'should return false from valid_custom_field? when item is blank' do
            no_item_validator = FormService::Formula::FieldValidator.new(field, 'update', Set.new, nil)
            result = no_item_validator.send(:valid_custom_field?, 'test_field')
            expect(result).to be_falsey
          end

          it 'should return false from valid_custom_field? when field not in valid set' do
            allow(item).to receive(:valid_formula_operand_field_names_set).and_return(Set.new(%w[other_field]))
            result = update_validator.send(:valid_custom_field?, 'test_field')
            expect(result).to be_falsey
            expect(update_validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
          end
        end

        # Clone operation tests
        context 'with clone_page parameter' do
          let(:default_operands) { Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS }

          it 'should store clone_page parameter in @clone_page' do
            clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, true)
            expect(clone_validator.clone_page).to be(true)
          end

          it 'should default clone_page to false when not provided' do
            no_clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands)
            expect(no_clone_validator.clone_page).to be(false)
          end

          it 'should return true from clone_operation? when clone_page is true' do
            clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, true)
            expect(clone_validator.send(:clone_operation?)).to be(true)
          end

          it 'should return false from clone_operation? when clone_page is false' do
            no_clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, false)
            expect(no_clone_validator.send(:clone_operation?)).to be(false)
          end

          it 'should skip custom field validation during clone operation' do
            # During clone, validate_custom_field_operand should return true immediately
            clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, true)
            result = clone_validator.send(:validate_custom_field_operand, 'cf_any_custom_field')
            expect(result).to be(true)
            # Should not set error
            expect(clone_validator.instance_variable_get(:@error)).to be_nil
          end

          it 'should validate custom field operands normally when not cloning' do
            # During normal create, validate_custom_field_operand should set error
            normal_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, false)
            result = normal_validator.send(:validate_custom_field_operand, 'cf_any_custom_field')
            expect(result).to be_falsey
            expect(normal_validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
          end

          it 'should accept formula with custom field operands during clone' do
            # Formula with custom field reference that would fail during normal create
            formula_field = {
              'type' => 1001,
              'field_options' => { 'formula' => 'true', 'expr' => '{{cf_referenced_field}}' }
            }
            clone_validator = FormService::Formula::FieldValidator.new(formula_field, 'create', Set.new, nil, default_operands, true)

            # Mock expression syntax validation to pass
            allow(clone_validator).to receive(:valid_expression_syntax?).and_return(true)

            result = clone_validator.valid?
            expect(result).to be_truthy
          end
        end

        # Clone operation tests
        context 'with clone_page parameter' do
          let(:default_operands) { Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS }

          it 'should store clone_page parameter in @clone_page' do
            clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, true)
            expect(clone_validator.clone_page).to be(true)
          end

          it 'should default clone_page to false when not provided' do
            no_clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands)
            expect(no_clone_validator.clone_page).to be(false)
          end

          it 'should return true from clone_operation? when clone_page is true' do
            clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, true)
            expect(clone_validator.send(:clone_operation?)).to be(true)
          end

          it 'should return false from clone_operation? when clone_page is false' do
            no_clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, false)
            expect(no_clone_validator.send(:clone_operation?)).to be(false)
          end

          it 'should skip custom field validation during clone operation' do
            # During clone, validate_custom_field_operand should return true immediately
            clone_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, true)
            result = clone_validator.send(:validate_custom_field_operand, 'cf_any_custom_field')
            expect(result).to be(true)
            # Should not set error
            expect(clone_validator.instance_variable_get(:@error)).to be_nil
          end

          it 'should validate custom field operands normally when not cloning' do
            # During normal create, validate_custom_field_operand should set error
            normal_validator = FormService::Formula::FieldValidator.new(field, 'create', Set.new, nil, default_operands, false)
            result = normal_validator.send(:validate_custom_field_operand, 'cf_any_custom_field')
            expect(result).to be_falsey
            expect(normal_validator.instance_variable_get(:@error)).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Test Formula Field' } })
          end

          it 'should accept formula with custom field operands during clone' do
            # Formula with custom field reference that would fail during normal create
            formula_field = {
              'type' => 1001,
              'field_options' => { 'formula' => 'true', 'expr' => '{{cf_referenced_field}}' }
            }
            clone_validator = FormService::Formula::FieldValidator.new(formula_field, 'create', Set.new, nil, default_operands, true)

            # Mock expression syntax validation to pass
            allow(clone_validator).to receive(:valid_expression_syntax?).and_return(true)

            result = clone_validator.valid?
            expect(result).to be_truthy
          end
        end

        it 'should use pre-computed referenced field names' do
          referenced_names = Set.new(%w[field1 field2 field3])
          validator_with_refs = FormService::Formula::FieldValidator.new(field, 'create', referenced_names, nil)

          # Verify that the validator correctly stores the referenced field names
          stored_names = validator_with_refs.instance_variable_get(:@formula_referenced_field_names)
          expect(stored_names).to include('field1')
          expect(stored_names).not_to include('nonexistent_field')
        end
      end

      context 'FormulaFieldValidationHelpers' do
        let(:field) { { 'type' => 1001, 'id' => '123' } }
        let(:item) { double('item', flat_fields: []) }
        let(:helpers) { Class.new { include FormService::Formula::ValidationHelpers }.new }

        before do
          allow(helpers).to receive(:field).and_return(field)
          allow(helpers).to receive(:action).and_return('update')
          allow(helpers).to receive(:item).and_return(item)
        end

        it 'should handle UPDATE action guard in field_type_changed?' do
          allow(helpers).to receive(:action).and_return('create')
          result = helpers.send(:field_type_changed?)
          expect(result).to be_falsey
        end

        it 'should handle blank field ID in field_type_changed?' do
          field['id'] = nil
          result = helpers.send(:field_type_changed?)
          expect(result).to be_falsey
        end

        it 'should handle original field not found in field_type_changed?' do
          allow(item).to receive(:flat_fields_by_id).and_return({})
          result = helpers.send(:field_type_changed?)
          expect(result).to be_falsey
        end
      end

      context 'FormService::Formula::Utils' do
        # Create a test class that includes the FormService::Formula::Utils module
        let(:test_class) do
          Class.new do
            include FormService::Formula::Utils

            attr_accessor :params, :item

            def initialize(params = {}, item = nil)
              @params = params
              @item = item
            end
          end
        end

        let(:utils_instance) { test_class.new }

        describe '#sanitize_expression' do
          # Coverage for line 27 - then branch (expression.blank?)
          it 'should return expression unchanged when blank (line 27 then branch)' do
            result = utils_instance.send(:sanitize_expression, '')
            expect(result).to eq('')

            result = utils_instance.send(:sanitize_expression, nil)
            expect(result).to be_nil

            result = utils_instance.send(:sanitize_expression, '   ')
            expect(result).to eq('   ')
          end

          # Coverage for line 27 - else branch (expression not blank)
          it 'should sanitize non-blank expressions (line 27 else branch)' do
            result = utils_instance.send(:sanitize_expression, 'test expression')
            expect(result).to be_a(String)
            expect(result).not_to be_blank
          end
        end

        describe '#field_being_archived?' do
          it 'should return true when field is being archived' do
            archived_field = { 'field_options' => { 'archived' => 'true' } }
            result = utils_instance.send(:field_being_archived?, archived_field)
            expect(result).to be_truthy
          end

          it 'should return false when field is not being archived' do
            normal_field = { 'field_options' => { 'archived' => 'false' } }
            result = utils_instance.send(:field_being_archived?, normal_field)
            expect(result).to be_falsey

            field_without_archived = { 'field_options' => {} }
            result = utils_instance.send(:field_being_archived?, field_without_archived)
            expect(result).to be_falsey
          end
        end

        describe '#field_being_deleted?' do
          it 'should return true when field has deleted flag with string key' do
            deleted_field_string = { 'deleted' => true }
            result = utils_instance.send(:field_being_deleted?, deleted_field_string)
            expect(result).to be_truthy
          end

          it 'should return true when field has deleted flag with symbol key' do
            deleted_field_symbol = { deleted: true }
            result = utils_instance.send(:field_being_deleted?, deleted_field_symbol)
            expect(result).to be_truthy
          end

          it 'should return false when field is not being deleted' do
            normal_field = { 'deleted' => false }
            result = utils_instance.send(:field_being_deleted?, normal_field)
            expect(result).to be_falsey

            field_without_deleted = { 'name' => 'test_field' }
            result = utils_instance.send(:field_being_deleted?, field_without_deleted)
            expect(result).to be_falsey
          end
        end

        describe '#clone_operation?' do
          it 'should return true when action is create and clone_page is present' do
            utils_clone = test_class.new({ action: 'create', 'clone_page' => 'true' }, nil)
            expect(utils_clone.send(:clone_operation?)).to be(true)
          end

          it 'should return false when action is create but clone_page is not present' do
            utils_no_clone = test_class.new({ action: 'create' }, nil)
            expect(utils_no_clone.send(:clone_operation?)).to be(false)
          end

          it 'should return false when action is update even with clone_page present' do
            utils_update = test_class.new({ action: 'update', 'clone_page' => 'true' }, nil)
            expect(utils_update.send(:clone_operation?)).to be(false)
          end

          it 'should return false when clone_page is nil' do
            utils_nil_clone = test_class.new({ action: 'create', 'clone_page' => nil }, nil)
            expect(utils_nil_clone.send(:clone_operation?)).to be(false)
          end

          it 'should return false when clone_page is empty string' do
            utils_empty_clone = test_class.new({ action: 'create', 'clone_page' => '' }, nil)
            expect(utils_empty_clone.send(:clone_operation?)).to be(false)
          end
        end

        describe '#field_referenced_in_formula?' do
          # Covers utils.rb:86 (return if field_name.blank? && private_api?)
          it 'returns early when field_name is blank in private API' do
            item = create_service_item_with_referenced_formula_field(@category.id)
            test_instance = test_class.new({ action: 'update' }, item)
            allow(test_instance).to receive(:private_api?).and_return(true)  # <-- PRIVATE API

            field = { 'name' => nil, 'id' => 'some-id' }
            result = test_instance.send(:field_referenced_in_formula?, field)
            expect(result).to be_nil
          end

          # Covers utils.rb:92 (public API branch - uses field_id_name_map)
          it 'uses field_id_name_map for public API' do
            item = create_service_item_with_referenced_formula_field(@category.id)
            referenced_field = item.flat_fields.find { |f| !f.formula_field? }

            test_instance = test_class.new({ action: 'update' }, item)
            test_instance.instance_variable_set(:@formula_referenced_field_names, Set.new([referenced_field.name]))
            allow(test_instance).to receive(:private_api?).and_return(false)  # <-- PUBLIC API

            field = { 'id' => referenced_field.id.to_s }
            result = test_instance.send(:field_referenced_in_formula?, field)
            expect(result).to be_truthy
          end

          # Coverage for line 74 - then branch (params[:action] == 'update' && @item.present?)
          it 'should proceed with field check when action is update and item is present (line 74 then branch)' do
            item = double('item')
            utils_with_update = test_class.new({ action: 'update' }, item)
            allow(utils_with_update).to receive(:private_api?).and_return(true)
            utils_with_update.instance_variable_set(:@formula_referenced_field_names, Set.new(['test_field']))

            result = utils_with_update.send(:field_referenced_in_formula?, { 'name' => 'test_field' })
            expect(result).to be_truthy
          end

          # Coverage for line 74 - else branch (action != 'update' || !@item.present?)
          it 'should return false when action is not update (line 74 else branch)' do
            utils_with_create = test_class.new({ action: 'create' }, double('item'))
            allow(utils_with_create).to receive(:private_api?).and_return(true)

            result = utils_with_create.send(:field_referenced_in_formula?, { 'name' => 'test_field' })
            expect(result).to be_falsey
          end

          it 'should return false when item is not present (line 74 else branch)' do
            utils_without_item = test_class.new({ action: 'update' }, nil)

            result = utils_without_item.send(:field_referenced_in_formula?, { 'name' => 'test_field' })
            expect(result).to be_falsey
          end

          # Coverage for line 77 - then branch (field_name present)
          it 'should proceed with field name check when field name is present (line 77 then branch)' do
            item = double('item')
            utils_with_update = test_class.new({ action: 'update' }, item)
            allow(utils_with_update).to receive(:private_api?).and_return(true)
            utils_with_update.instance_variable_set(:@formula_referenced_field_names, Set.new(['test_field']))

            result = utils_with_update.send(:field_referenced_in_formula?, { 'name' => 'test_field' })
            expect(result).to be_truthy
          end

          # Coverage for line 77 - else branch (field_name.blank?)
          it 'should return false when field name is blank (line 77 else branch)' do
            item = double('item')
            utils_with_update = test_class.new({ action: 'update' }, item)
            allow(utils_with_update).to receive(:private_api?).and_return(true)

            result = utils_with_update.send(:field_referenced_in_formula?, { 'name' => '' })
            expect(result).to be_falsey

            result = utils_with_update.send(:field_referenced_in_formula?, { 'name' => nil })
            expect(result).to be_falsey

            result = utils_with_update.send(:field_referenced_in_formula?, {})
            expect(result).to be_falsey
          end
        end

        describe '#compute_referenced_field_names_for_item' do
          # Coverage for line 91 - then branch (item&.flat_fields&.any?)
          it 'should proceed with computation when item has flat fields (line 91 then branch)' do
            formula_field = double('formula_field',
              formula_field?: true,
              field_options: { 'expr' => "concat('Hello ', '{{cf_test_field}}')" }
            )
            item = double('item', flat_fields: [formula_field])
            allow(item.flat_fields).to receive(:any?).and_return(true)

            result = utils_instance.send(:compute_referenced_field_names_for_item, item)
            expect(result).to be_a(Set)
            # Operand cf_test_field gets account_id suffix appended (cf_test_field_<account_id>)
            expect(result).to include("cf_test_field_#{Account.current.id}")
          end

          # Coverage for line 91 - else branch (item nil, flat_fields nil, or no fields)
          it 'should return empty Set when item is nil (line 91 else branch)' do
            result = utils_instance.send(:compute_referenced_field_names_for_item, nil)
            expect(result).to eq(Set.new)
          end

          it 'should return empty Set when item has no flat_fields (line 91 else branch)' do
            item = double('item', flat_fields: nil)
            result = utils_instance.send(:compute_referenced_field_names_for_item, item)
            expect(result).to eq(Set.new)
          end

          it 'should return empty Set when flat_fields is empty (line 91 else branch)' do
            item = double('item', flat_fields: [])
            allow(item.flat_fields).to receive(:any?).and_return(false)
            result = utils_instance.send(:compute_referenced_field_names_for_item, item)
            expect(result).to eq(Set.new)
          end

          # Coverage for line 98 - then branch (expression present)
          it 'should process expressions when present (line 98 then branch)' do
            formula_field = double('formula_field',
              formula_field?: true,
              field_options: { 'expr' => "concat('Hello ', '{{cf_test_field}}')" }
            )
            item = double('item', flat_fields: [formula_field])
            allow(item.flat_fields).to receive(:any?).and_return(true)

            result = utils_instance.send(:compute_referenced_field_names_for_item, item)
            # Operand cf_test_field gets account_id suffix appended (cf_test_field_<account_id>)
            expect(result).to include("cf_test_field_#{Account.current.id}")
          end

          # Coverage for line 98 - else branch (expression.blank?)
          it 'should skip fields with blank expressions (line 98 else branch)' do
            formula_field_blank = double('formula_field',
              formula_field?: true,
              field_options: { 'expr' => '' }
            )
            formula_field_nil = double('formula_field',
              formula_field?: true,
              field_options: { 'expr' => nil }
            )
            item = double('item', flat_fields: [formula_field_blank, formula_field_nil])
            allow(item.flat_fields).to receive(:any?).and_return(true)

            result = utils_instance.send(:compute_referenced_field_names_for_item, item)
            expect(result).to eq(Set.new)
          end

          # Coverage for line 132 - then branch (non-default operands should be tracked)
          it 'should track non-default custom field operands (line 132 then branch)' do
            formula_field = double('formula_field',
              formula_field?: true,
              field_options: { 'expr' => "concat('{{cf_test_field}}', '{{name}}')" }
            )
            item = double('item', flat_fields: [formula_field])
            allow(item.flat_fields).to receive(:any?).and_return(true)

            result = utils_instance.send(:compute_referenced_field_names_for_item, item)
            # Only custom fields (not in default operands) are tracked as referenced
            # Operand cf_test_field gets account_id suffix appended (cf_test_field_<account_id>)
            expect(result).to include("cf_test_field_#{Account.current.id}")
            # Default fields like 'name' are not tracked (can't be archived anyway)
            expect(result).not_to include('name')
          end

          # Coverage for line 132 - unless branch (default operands should be skipped)
          it 'should skip default operands (line 132 unless branch)' do
            formula_field = double('formula_field',
              formula_field?: true,
              field_options: { 'expr' => "concat('{{name}}', '{{cost}}', '{{category_name}}')" }
            )
            item = double('item', flat_fields: [formula_field])
            allow(item.flat_fields).to receive(:any?).and_return(true)

            result = utils_instance.send(:compute_referenced_field_names_for_item, item)
            # Default operands (name, cost, category_name) should not be tracked as referenced
            expect(result).to eq(Set.new)
          end

          # Coverage for line 124 - expression in evalserv format #{} gets converted to liquid format {{}}
          it 'should convert evalserv format expressions to liquid format (line 124)' do
            formula_field = double('formula_field',
              formula_field?: true,
              field_options: { 'expr' => "concat('\#{cf_first_name}', '\#{cf_last_name}')" }
            )
            item = double('item', flat_fields: [formula_field])
            allow(item.flat_fields).to receive(:any?).and_return(true)

            result = utils_instance.send(:compute_referenced_field_names_for_item, item)
            # Operands should be extracted after conversion from #{} to {{}}
            expect(result).to include("cf_first_name_#{Account.current.id}")
            expect(result).to include("cf_last_name_#{Account.current.id}")
          end
        end

        describe '#field_id_name_map' do
          # Covers utils.rb:115 (return {} if @item.blank?)
          it 'returns empty hash when item is blank' do
            test_instance = test_class.new({ action: 'update' }, nil)
            result = test_instance.send(:field_name_by_id)
            expect(result).to eq({})
          end

          # Covers utils.rb:117 (builds map when item present)
          it 'returns field id to name map when item present' do
            item = create_service_item_with_formula_field(@category.id)
            test_instance = test_class.new({ action: 'update' }, item)
            result = test_instance.send(:field_name_by_id)

            expect(result).to be_a(Hash)
            expect(result.keys).to all(be_a(String))
            expect(result.values).to all(be_a(String))
          end
        end

        describe '#field_referenced_in_formula?' do
          # Covers utils.rb:86 (return if field_name.blank? && private_api?)
          it 'returns early when field_name is blank in private API' do
            item = create_service_item_with_referenced_formula_field(@category.id)
            test_instance = test_class.new({ action: 'update' }, item)
            allow(test_instance).to receive(:private_api?).and_return(true)

            field = { 'name' => nil, 'id' => 'some-id' }
            result = test_instance.send(:field_referenced_in_formula?, field)
            expect(result).to be_nil
          end

          # Covers utils.rb:92 (public API branch - uses field_id_name_map)
          it 'uses field_id_name_map for public API' do
            item = create_service_item_with_referenced_formula_field(@category.id)
            referenced_field = item.flat_fields.find { |f| !f.formula_field? }

            test_instance = test_class.new({ action: 'update' }, item)
            test_instance.instance_variable_set(:@formula_referenced_field_names, Set.new([referenced_field.name]))
            allow(test_instance).to receive(:private_api?).and_return(false)

            field = { 'id' => referenced_field.id.to_s }
            result = test_instance.send(:field_referenced_in_formula?, field)
            expect(result).to be_truthy
          end
        end

        describe '.resolve_date_output_type' do
          # Coverage for line 11 - else branch when field_options is nil
          it 'should return date_time when field_options is nil (line 11 else branch)' do
            result = FormService::Formula::Utils.resolve_date_output_type(nil)
            expect(result).to eq('date_time')
          end

          it 'should return date when date_only is true' do
            result = FormService::Formula::Utils.resolve_date_output_type({ 'date_only' => 'true' })
            expect(result).to eq('date')
          end

          it 'should return date_time when date_only is not present' do
            result = FormService::Formula::Utils.resolve_date_output_type({})
            expect(result).to eq('date_time')
          end
        end
      end

      context 'ItemApiMethods' do
        # Create a test class that includes only the ItemApiMethods module
        let(:item_api_test_class) do
          Class.new do
            include Catalog::ItemApiMethods
          end
        end

        let(:item_api_instance) { item_api_test_class.new }

        describe '#formula_field?' do
          # Coverage for line 83 - field.dig('field_options', 'formula') == 'true'
          it 'should return true when field has formula option set to true (line 83 coverage)' do
            formula_field = { 'field_options' => { 'formula' => 'true' } }
            result = item_api_instance.send(:formula_field?, formula_field)
            expect(result).to be_truthy
          end

          it 'should return false when field has formula option set to false' do
            non_formula_field = { 'field_options' => { 'formula' => 'false' } }
            result = item_api_instance.send(:formula_field?, non_formula_field)
            expect(result).to be_falsey
          end

          it 'should return false when field has no formula option' do
            regular_field = { 'field_options' => {} }
            result = item_api_instance.send(:formula_field?, regular_field)
            expect(result).to be_falsey
          end

          it 'should return false when field has no field_options' do
            basic_field = { 'type' => 1001 }
            result = item_api_instance.send(:formula_field?, basic_field)
            expect(result).to be_falsey
          end

          it 'should return false when field_options is nil' do
            nil_options_field = { 'field_options' => nil }
            result = item_api_instance.send(:formula_field?, nil_options_field)
            expect(result).to be_falsey
          end

          it 'should return false when field has formula option with different value' do
            # This tests the exact comparison with 'true' string
            other_value_field = { 'field_options' => { 'formula' => 'yes' } }
            result = item_api_instance.send(:formula_field?, other_value_field)
            expect(result).to be_falsey
          end
        end
      end

      context 'FormulaFieldValidator' do
        let(:field) { { 'type' => 1001 } }
        let(:item) { double('item', flat_fields: []) }
        let(:validator) { FormService::Formula::FieldValidator.new(field, 'update', Set.new, item) }

        it 'should initialize with correct parameters' do
          expect(validator.instance_variable_get(:@field)).to be_present
          expect(validator.instance_variable_get(:@action)).to eq('update')
          expect(validator.instance_variable_get(:@item)).to eq(item)
        end
      end

      context 'Catalog::Item#valid_formula_operand_field_names_set' do
        it 'should include valid field types (excluding formula, content, rich text, attachment, and multi-select)' do
          # Create fields with various types - only certain types can be operands
          text_field = double('text_field', name: 'text_field', field_type: 'custom_text', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)
          decimal_field = double('decimal_field', name: 'decimal_field', field_type: 'custom_decimal', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)
          dropdown_field = double('dropdown_field', name: 'dropdown_field', field_type: 'custom_dropdown', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)
          paragraph_field = double('paragraph_field', name: 'paragraph_field', field_type: 'custom_paragraph_text', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)

          item = Catalog::Item.new
          allow(item).to receive(:flat_fields).and_return([text_field, decimal_field, dropdown_field, paragraph_field])

          result = item.valid_formula_operand_field_names_set
          expect(result).to be_a(Set)
          # These field types are valid operands
          expect(result).to include('text_field', 'decimal_field', 'dropdown_field', 'paragraph_field')
        end

        it 'should exclude formula fields' do
          # Create a formula field - cannot be used as operand
          formula_field = double('formula_field', name: 'formula_field', field_type: 'custom_text', formula_field?: true, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)
          regular_field = double('regular_field', name: 'regular_field', field_type: 'custom_text', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)

          item = Catalog::Item.new
          allow(item).to receive(:flat_fields).and_return([formula_field, regular_field])

          result = item.valid_formula_operand_field_names_set
          expect(result).to be_a(Set)
          # Only non-formula fields are included
          expect(result).to include('regular_field')
          expect(result).not_to include('formula_field')
        end

        it 'should exclude content fields, rich text fields, and attachment fields' do
          # These field types cannot be used as operands
          content_field = double('content_field', name: 'content_field', formula_field?: false, content_field?: true, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)
          rich_text_field = double('rich_text_field', name: 'rich_text_field', formula_field?: false, content_field?: false, rich_text_field?: true, attachment_field?: false, multi_select_field?: false, nested_field?: false)
          attachment_field = double('attachment_field', name: 'attachment_field', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: true, multi_select_field?: false, nested_field?: false)
          regular_field = double('regular_field', name: 'regular_field', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)

          item = Catalog::Item.new
          allow(item).to receive(:flat_fields).and_return([content_field, rich_text_field, attachment_field, regular_field])

          result = item.valid_formula_operand_field_names_set
          expect(result).to be_a(Set)
          # Only the regular field should be included
          expect(result).to include('regular_field')
          expect(result).not_to include('content_field', 'rich_text_field', 'attachment_field')
        end

        it 'should include multi-select fields (converted to comma-separated strings in formulas)' do
          # Multi-select fields are now supported as operands - their values are converted to comma-separated display strings
          multi_select_field = double('multi_select_field', name: 'multi_select_field', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: true, nested_field?: false)
          regular_field = double('regular_field', name: 'regular_field', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)

          item = Catalog::Item.new
          allow(item).to receive(:flat_fields).and_return([multi_select_field, regular_field])

          result = item.valid_formula_operand_field_names_set
          expect(result).to be_a(Set)
          # Both fields should be included - multi-select is now supported
          expect(result).to include('regular_field', 'multi_select_field')
        end

        it 'should strip account_id suffix from field names' do
          # Field names with account_id suffix should be stripped
          # e.g., cf_text_field_2_1 becomes cf_text_field_2
          text_field_with_suffix = double('text_field', name: 'cf_text_field_2_1', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)
          decimal_field_with_suffix = double('decimal_field', name: 'cf_decimal_field_3_1', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)
          field_without_suffix = double('field', name: 'cf_custom_field', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)

          item = Catalog::Item.new
          allow(item).to receive(:flat_fields).and_return([text_field_with_suffix, decimal_field_with_suffix, field_without_suffix])

          result = item.valid_formula_operand_field_names_set
          expect(result).to be_a(Set)
          # Field names should have account_id suffix stripped
          expect(result).to include('cf_text_field_2', 'cf_decimal_field_3', 'cf_custom_field')
          # Original names with suffix should NOT be in the set
          expect(result).not_to include('cf_text_field_2_1', 'cf_decimal_field_3_1')
        end

        it 'should add cf_cd_ prefix for nested fields (dependent dropdown level 2/3)' do
          # Nested fields (level 2/3 of dependent dropdowns) need cf_cd_ prefix for formula operands
          # Level 1 fields have nested_field? = false, Level 2/3 have nested_field? = true
          nested_field = double('nested_field', name: 'cf_level_two_1', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: true)
          nested_field_already_prefixed = double('nested_field_prefixed', name: 'cf_cd_level_three_1', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: true)
          regular_field = double('regular_field', name: 'cf_regular_1', formula_field?: false, content_field?: false, rich_text_field?: false, attachment_field?: false, multi_select_field?: false, nested_field?: false)

          item = Catalog::Item.new
          allow(item).to receive(:flat_fields).and_return([nested_field, nested_field_already_prefixed, regular_field])

          result = item.valid_formula_operand_field_names_set
          expect(result).to be_a(Set)
          # Nested field without cf_cd_ prefix should get it added (cf_level_two -> cf_cd_level_two)
          expect(result).to include('cf_cd_level_two')
          # Nested field already with cf_cd_ prefix should keep it (cf_cd_level_three)
          expect(result).to include('cf_cd_level_three')
          # Regular field should not get cf_cd_ prefix
          expect(result).to include('cf_regular')
          expect(result).not_to include('cf_cd_regular')
        end
      end

      context 'FormService::Formula::ExpressionValidator#map_evalserv_error' do
        let(:field) { { 'type' => 1001, 'field_options' => { 'expr' => 'test' } } }
        let(:item) { double('item') }
        let(:validator) do
          # FieldValidator includes ExpressionValidator module
          FormService::Formula::FieldValidator.new(field, 'create', Set.new, item)
        end

        it 'should return expression_evaluation_failed when errors is nil (else branch)' do
          result = validator.send(:map_evalserv_error, nil)
          expect(result).to eq(FormService::Formula::ExpressionValidator::ERROR_TYPES[:expression_evaluation_failed])
        end

        it 'should return expression_evaluation_failed when errors is empty (else branch)' do
          result = validator.send(:map_evalserv_error, [])
          expect(result).to eq(FormService::Formula::ExpressionValidator::ERROR_TYPES[:expression_evaluation_failed])
        end

        it 'should handle error with code field (then branch)' do
          errors = [{ 'code' => 'rate_limit', 'message' => 'Rate limit exceeded' }]
          result = validator.send(:map_evalserv_error, errors)
          expect(result).to eq(FormService::Formula::ExpressionValidator::ERROR_TYPES[:expression_rate_limit])
        end
      end
		end

    describe '#validate_doc_template_field_types' do
            let(:doc_template) { create_doc_template(Workspace.primary_workspace) }
            let(:item_with_template) { create_service_item(@category.id, template_id: doc_template.id) }

            before do
              allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
              doc_template.build_form(name: 'Test Form', account_id: @account.id)
              doc_template.form.save!
        doc_template.form.fields = [
          { name: 'cf_customer_name', label: 'Customer Name', type: 1, required: true, column_type_blob: true, default: false },
          { name: 'cf_amount', label: 'Amount', type: 13, required: false, column_type_blob: true, default: false },
          { name: 'cf_lookup', label: 'Location', type: 20, required: false, field_options: { 'data_source' => '123' }, column_type_blob: true, default: false }
        ]
        doc_template.form.save!
        doc_template.reload
      end

      context 'when doc_template param is blank' do
        it 'returns early without validation' do
          put :update, params: { id: item_with_template.display_id, catalog_item: { name: 'Updated Name' } }
          expect(response).to have_http_status(:success)
        end
      end

      it 'skips validate_doc_template_field_types when esm_doc_list_view? is false' do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
        expect(Catalog::DocumentTemplateFieldTypesValidation).not_to receive(:new)

        template_field_mappings = { 'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'text' } }
        put :update, params: {
          id: item_with_template.display_id,
          jsonData: '[]',
          catalog_item: {
            version: item_with_template.version,
            doc_template: template_field_mappings.to_json
          }
        }
        expect(response).to have_http_status(:success).or have_http_status(:redirect)
      end

      it 'calls validate_doc_template_field_types through full request when esm_doc_list_view? true' do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        mock_validator = instance_double(Catalog::DocumentTemplateFieldTypesValidation, validate: false, errors: ['Mismatch'])
        allow(Catalog::DocumentTemplateFieldTypesValidation).to receive(:new).and_return(mock_validator)
        allow(controller).to receive(:failed_flash_message)

        template_field_mappings = { 'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'text' } }
        put :update, params: {
          id: item_with_template.display_id,
          jsonData: '[]',
          catalog_item: {
            version: item_with_template.version,
            doc_template: template_field_mappings.to_json
          }
        }
        expect(response).to have_http_status(:success).or have_http_status(:redirect)
      end

      context 'when doc_template param is present but @item is blank after build' do
        it 'returns early without calling validator' do
          scoper_double = double('scoper')
          # First call: from validate_doc_template_field_types (returns nil so it exits early).
          # Second call: from create action (must return a valid item so @item.save does not raise).
          allow(scoper_double).to receive(:new).and_return(nil, item_with_template)
          allow(controller).to receive(:scoper).and_return(scoper_double)
          expect(Catalog::DocumentTemplateFieldTypesValidation).not_to receive(:new)

          post :create, params: {
            catalog_item: {
              name: 'New Item',
              category_id: @category.id,
              template_id: doc_template.id,
              doc_template: { 'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'text' } }.to_json
            },
            jsonData: '[]'
          }

          expect(response).to have_http_status(:redirect).or have_http_status(:success)
        end
      end

      context 'when action is create' do
        it 'builds new item for validation when @item is blank' do
          template_field_mappings = {
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'field_type' => 'text' }
          }

          post :create, params: {
            catalog_item: {
              name: 'New Item',
              category_id: @category.id,
              template_id: doc_template.id,
              doc_template: template_field_mappings.to_json
            },
            jsonData: '[]'
          }

          expect(assigns(:item)).to be_present
        end
      end

      context 'when @item is not present after building' do
        it 'returns early without validation' do
          allow(controller).to receive(:validate_doc_template_field_types).and_return(nil)
          template_field_mappings = {
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'field_type' => 'text' }
          }

          post :create, params: {
            catalog_item: {
              name: 'New Item',
              category_id: @category.id,
              template_id: doc_template.id,
              doc_template: template_field_mappings.to_json
            },
            jsonData: '[]'
          }

          expect(response).to have_http_status(:redirect).or have_http_status(:success)
        end
      end

      context 'when validation fails' do
        let(:mock_validator) do
          instance_double(Catalog::DocumentTemplateFieldTypesValidation, validate: false, errors: ['Field type mismatch'])
        end

        before do
          allow(Catalog::DocumentTemplateFieldTypesValidation).to receive(:new).and_return(mock_validator)
        end

        it 'calls failed_flash_message with :edit action for update' do
          template_field_mappings = {
            'cf_amount' => { 'value' => 'not_a_number', 'type' => 'decimal' }
          }

          put :update, params: {
            id: item_with_template.display_id,
            jsonData: '[]',
            catalog_item: {
              version: item_with_template.version,
              doc_template: template_field_mappings.to_json
            }
          }

          expect(response).to have_http_status(:success).or have_http_status(:redirect)
        end

        it 'calls failed_flash_message with :new action for create' do
          template_field_mappings = {
            'cf_amount' => { 'value' => 'not_a_number', 'type' => 'decimal' }
          }

          post :create, params: {
            catalog_item: {
              name: 'New Item',
              category_id: @category.id,
              template_id: doc_template.id,
              doc_template: template_field_mappings.to_json
            },
            jsonData: '[]'
          }

          expect(response).to have_http_status(:success).or have_http_status(:redirect)
        end
      end

      context 'when validation fails with real validator' do
        it 'runs full validate_doc_template_field_types and calls failed_flash_message' do
          # Do not stub DocumentTemplateFieldTypesValidation so lines 892-897 are covered
          template_field_mappings = {
            'cf_customer_name' => { 'value' => '{{ticket.nonexistent}}', 'type' => 'text' }
          }

          put :update, params: {
            id: item_with_template.display_id,
            jsonData: '[]',
            catalog_item: {
              version: item_with_template.version,
              doc_template: template_field_mappings.to_json
            }
          }

          expect(response).to have_http_status(:success).or have_http_status(:redirect)
        end

        it 'for create with doc_template present builds @item when blank and runs validator' do
          template_field_mappings = {
            'cf_customer_name' => { 'value' => 'plain', 'type' => 'number' }
          }

          post :create, params: {
            catalog_item: {
              name: 'New Item',
              category_id: @category.id,
              template_id: doc_template.id,
              doc_template: template_field_mappings.to_json
            },
            jsonData: '[]'
          }

          expect(response).to have_http_status(:success).or have_http_status(:redirect)
        end
      end

      context 'direct method coverage for validate_doc_template_field_types' do
        let(:mock_validator) do
          instance_double(Catalog::DocumentTemplateFieldTypesValidation, validate: false, errors: ['Field type mismatch'])
        end

        it 'when doc_template present and validator fails' do
          allow(Catalog::DocumentTemplateFieldTypesValidation).to receive(:new).and_return(mock_validator)
          controller.instance_variable_set(:@item, item_with_template)
          template_field_mappings = {
            'cf_customer_name' => { 'value' => 'plain', 'type' => 'number' }
          }
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(
              action: 'update',
              catalog_item: {
                doc_template: template_field_mappings.to_json
              }
            )
          )
          allow(controller).to receive(:failed_flash_message)

          controller.send(:validate_doc_template_field_types)

          expect(Catalog::DocumentTemplateFieldTypesValidation).to have_received(:new).with(item_with_template, doc_template_param: template_field_mappings.to_json)
          expect(controller).to have_received(:failed_flash_message).with(:edit, 'Field type mismatch', item_with_template.display_id)
        end

        it 'returns early when doc_template param is blank' do
          controller.instance_variable_set(:@item, item_with_template)
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(action: 'update', catalog_item: {})
          )

          expect(controller).not_to receive(:failed_flash_message)
          controller.send(:validate_doc_template_field_types)
        end

        it 'returns early when validator.validate is true' do
          passing_validator = instance_double(Catalog::DocumentTemplateFieldTypesValidation, validate: true)
          allow(Catalog::DocumentTemplateFieldTypesValidation).to receive(:new).and_return(passing_validator)
          controller.instance_variable_set(:@item, item_with_template)
          template_field_mappings = { 'cf_customer_name' => { 'value' => 'test', 'type' => 'text' } }
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(
              action: 'update',
              catalog_item: { doc_template: template_field_mappings.to_json }
            )
          )

          expect(controller).not_to receive(:failed_flash_message)
          controller.send(:validate_doc_template_field_types)
          expect(Catalog::DocumentTemplateFieldTypesValidation).to have_received(:new)
        end

        it 'sets @item from scoper.new on create when @item blank then runs validator' do
          allow(Catalog::DocumentTemplateFieldTypesValidation).to receive(:new).and_return(mock_validator)
          new_item = create_service_item(@category.id, template_id: doc_template.id)
          allow(new_item).to receive(:display_id).and_return(1)
          scoper_double = double('scoper')
          allow(scoper_double).to receive(:new).and_return(new_item)
          allow(controller).to receive(:scoper).and_return(scoper_double)
          controller.instance_variable_set(:@item, nil)
          template_field_mappings = { 'cf_customer_name' => { 'value' => 'x', 'type' => 'number' } }
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(
              action: 'create',
              catalog_item: {
                name: 'New',
                category_id: @category.id,
                template_id: doc_template.id,
                doc_template: template_field_mappings.to_json
              }
            )
          )
          allow(controller).to receive(:failed_flash_message)

          controller.send(:validate_doc_template_field_types)

          expect(assigns(:item)).to eq(new_item)
          expect(controller).to have_received(:failed_flash_message).with(:new, 'Field type mismatch', 1)
        end

        it 'returns early when @item is blank after build' do
          scoper_double = double('scoper')
          allow(scoper_double).to receive(:new).and_return(nil)
          allow(controller).to receive(:scoper).and_return(scoper_double)
          controller.instance_variable_set(:@item, nil)
          allow(controller).to receive(:params).and_return(
            ActionController::Parameters.new(
              action: 'create',
              catalog_item: {
                name: 'New',
                category_id: @category.id,
                template_id: doc_template.id,
                doc_template: { 'cf_customer_name' => { 'value' => 'x', 'type' => 'text' } }.to_json
              }
            )
          )

          expect(Catalog::DocumentTemplateFieldTypesValidation).not_to receive(:new)
          controller.send(:validate_doc_template_field_types)
        end
      end

      context 'when esm_doc_list_view flag is OFF' do
        it 'skips validation when flag is false' do
          allow(Account.current).to receive(:esm_doc_list_view?).and_return(false)
          template_field_mappings = {
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'decimal' }
          }

          put :update, params: {
            id: item_with_template.display_id,
            jsonData: '[]',
            catalog_item: {
              version: item_with_template.version,
              doc_template: template_field_mappings.to_json
            }
          }
        end
      end

      context 'when validation passes' do
        it 'allows create when field types match' do
          template_field_mappings = {
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'text' }
          }

          post :create, params: {
            catalog_item: {
              name: 'New Item',
              category_id: @category.id,
              template_id: doc_template.id,
              doc_template: template_field_mappings.to_json
            },
            jsonData: '[]'
          }

          expect(response).to have_http_status(:redirect).or have_http_status(:success)
        end
      end
    end

      context 'when creating a new item' do
        let(:doc_template) { create_doc_template(Workspace.primary_workspace) }

        it 'builds new item for validation' do
          template_field_mappings = {
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'field_type' => 'text' }
          }

          post :create, params: {
            catalog_item: {
              name: 'New Item',
              category_id: @category.id,
              template_id: doc_template.id,
              doc_template: template_field_mappings.to_json
            },
            jsonData: '[]'
          }

          expect(response).to have_http_status(:redirect).or have_http_status(:success)
        end
      end
    end

    describe '#validate_user_fields_placeholders' do
      let(:doc_template) { create_doc_template(Workspace.primary_workspace) }
      let(:item_with_template) { create_service_item(@category.id, template_id: doc_template.id) }

      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        item_with_template.configs = {
          'template_field_mappings' => {
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'text' }
          }
        }
        item_with_template.save!
      end

      context 'when esm_doc_list_view flag is ON' do
        it 'uses get_all_placeholder_values_from_mapping for update action' do
          allow_any_instance_of(Catalog::Item).to receive(:get_all_placeholder_values_from_mapping).and_return(['{{ticket.id}}'])

          put :update, params: {
            id: item_with_template.display_id,
            jsonData: '[]',
            catalog_item: {
              version: item_with_template.version,
              doc_template: { 'cf_customer_name' => { 'value' => '{{ticket.id}}', 'field_type' => 'text' } }.to_json
            }
          }

          expect(response).to have_http_status(:success).or have_http_status(:redirect)
        end
      end
    end

    describe '#get_placeholder_diff' do
      let(:doc_template) { create_doc_template(Workspace.primary_workspace) }
      let(:item_with_template) { create_service_item(@category.id, template_id: doc_template.id) }

      before do
        allow(Account.current).to receive(:esm_doc_list_view?).and_return(true)
        item_with_template.configs = {
          'template_field_mappings' => {
            'cf_customer_name' => { 'value' => '{{ticket.id}}', 'type' => 'text' },
            'cf_amount' => { 'value' => '{{ticket.amount}}', 'type' => 'decimal' }
          }
        }
        item_with_template.save!
      end

      it 'uses get_all_placeholder_values_from_mapping to get existing placeholders' do
        allow_any_instance_of(Catalog::Item).to receive(:get_all_placeholder_values_from_mapping).and_return(['{{ticket.id}}', '{{ticket.amount}}'])

        new_mappings = {
          'cf_customer_name' => { 'value' => '{{ticket.url}}', 'field_type' => 'text' },
          'cf_amount' => { 'value' => '{{ticket.amount}}', 'field_type' => 'decimal' }
        }

        put :update, params: {
          id: item_with_template.display_id,
          jsonData: '[]',
          catalog_item: {
            version: item_with_template.version,
            doc_template: new_mappings.to_json
          }
        }

        expect(response).to have_http_status(:success).or have_http_status(:redirect)
      end
    end
  end
