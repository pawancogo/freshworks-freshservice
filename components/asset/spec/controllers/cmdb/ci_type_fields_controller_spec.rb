require_relative '../../spec_helper'

describe Cmdb::CiTypeFieldsController do
		include Cmdb::CmdbTestHelper
  	include ConfigHelper

  	setup :activate_authlogic

  	before do
      @account.reload
      log_in(@agent)
  	end

  	before_all do
  		@id = @account.ci_types.first.id
  	end

  	describe 'GET #edit and #edit_ci_types' do

  		
  		it 'renders edit page' do
  			get :edit, params: { :id => @id }
  			response.should render_template "cmdb/ci_type_fields/edit"
  			response.body.should =~ /#{@account.ci_types.find_by(id: @id).label}/
  		end

  		it 'renders rjs' do
  			get :edit_ci_types, params: { :id =>@id }
  			response.should render_template "cmdb/ci_type_fields/edit_ci_types"
  		end
  	end

  	describe 'POST #update' do

  		before_all do
  			@name = Faker::Lorem.characters(number: 30)
  		end

  		it 'update the ci type fields' do
  			post :update, params: { id: @id, jsonData: json_data(name: @name) }
  			flash[:notice].should eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @account.ci_types.find_by(id: @id).label)
  			@account.ci_types.find_by(id: @id).ci_type_fields.where(label: @name).size.should eql 1
  			response.should redirect_to "/cmdb/ci_types"
  		end

    it 'update the ci type fields when the field label is within 255 character' do
      name = Faker::Lorem.characters(number: 50)
      post :update, params: { id: @id, jsonData: json_data(name: name) }
      flash[:notice].should eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @account.ci_types.find_by(id: @id).label)
      @account.ci_types.find_by(id: @id).ci_type_fields.where(label: name).size.should eql 1
      response.should redirect_to '/cmdb/ci_types'
    end

    it 'should not update the ci type fields when the field label is more than 255 character' do
      name = Faker::Lorem.characters(number: 254) # The name  will be suffixed with the ci_type_id and will increase the length (eg Sample_8)
      post :update, params: { id: @id, jsonData: json_data(name: name) }
      error = 'is too long (maximum is 255 characters)'
      expect(flash[:error]).to include(error)
    end

    it 'should not update the ci type nested fields - create if  field label is more than 255 character' do
      level1_label = Faker::Lorem.characters(number: 260)
      levels = [{ label: level1_label, level: 2, position: 1, type: 'dropdown', action: 'edit'}]
      post :update, params: { id: @id, jsonData: json_data(name: @name, field_type: 'nested_field', levels: levels) }
      error = 'is too long (maximum is 255 characters)'
      expect(flash[:error]).to include(error)
    end

			it 'should update the ci type nested fields - create' do
				level1_label = Faker::Lorem.characters(number: 30)
				levels = [{ label: level1_label, level: 2, position: 1, type: 'dropdown', action: 'edit'}]
				post :update, params: { id: @id, jsonData: json_data(name: @name, field_type: 'nested_field', levels: levels) }
				expect(@account.ci_type_fields.find_by(label: @name).levels[0][:label]).to eql(level1_label)
				flash[:notice].should eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @account.ci_types.find_by(id: @id).label)
				response.should redirect_to "/cmdb/ci_types"
			end

			it 'should not update the ci type nested fields when invalid attribute sent' do
				ci_type_field = create_nested_custom_field(ci_type_id: @id)
				level1_label = Faker::Lorem.characters(number: 30)
				levels = [ci_type_field.levels[0]]
				levels[0][:action] = 'edit'
				levels[0][:label] = level1_label
				test_instance = Object.new.extend(Itil::CustomFieldMethods)
				test_instance.instance_variable_set('@custom_field_permit_keys', nil)
				test_instance.instance_variable_set('@custom_field_obj', ci_type_field.ci_type.all_ci_type_fields)
				field_data = { id: ci_type_field.id, field_type: 'nested_field', label: @name, description: '', type: 'text',
					active: true, required: false, choices: [], levels: levels, action: 'edit' }
				test_instance.edit_field(field_data)
			rescue => e
				expect(e.class).to be_eql(ActiveRecord::UnknownAttributeError)
			end

			it 'should update the ci type nested fields - update' do
				ci_type_field = create_nested_custom_field(ci_type_id: @id)
				level1_label = Faker::Lorem.characters(number: 30)
				levels = [ci_type_field.levels[0]]
				levels[0][:action] = 'edit'
				levels[0][:label] = level1_label
				post :update, params: { id: @id, jsonData: json_data(name: @name, field_type: 'nested_field', levels: levels, action: 'edit', id: ci_type_field.id) }
				expect(@account.ci_type_fields.find_by(label: @name).levels[0][:label]).to eql(level1_label)
				response.should redirect_to "/cmdb/ci_types"
			end

			it 'should ignore invalid param account_id and succeed the update' do
				ci_type_field = create_nested_custom_field(ci_type_id: @id)
				level1_label = Faker::Lorem.characters(number: 30)
				levels = [ci_type_field.levels[0]]
				levels[0][:action] = 'edit'
				levels[0][:label] = level1_label
				post :update, params: { id: @id, jsonData: json_data(name: @name, account_id: @account.id + 1, field_type: 'nested_field', levels: levels, action: 'edit', id: ci_type_field.id) }
				ci_type = @account.ci_type_fields.find_by(label: @name)
				expect(ci_type.account_id).to eql(@account.id)
			end

			it 'should redirect(render 302) when update fails' do
				ci_type_field = create_nested_custom_field(ci_type_id: @id)
				level1_label = Faker::Lorem.characters(number: 30)
				levels = [ci_type_field.levels[0]]
				levels[0][:action] = 'edit'
				levels[0][:label] = level1_label
				allow_any_instance_of(Cmdb::CiTypeField).to receive(:update).and_return(false)
				allow_any_instance_of(Cmdb::NestedField).to receive(:update).and_return(false)
				post :update, params: { id: @id, jsonData: json_data(name: @name, field_type: 'nested_field', levels: levels, action: 'edit', id: ci_type_field.id) }
				expect(response.status).to be_eql(302)
			end

  		it 'on update renders error message' do
    # Hack - since this test case depended on order of execution adding additional post request to maintain same.
				post :update, params: { id: @id, jsonData: json_data(name: @name) }
				flash[:notice].should eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @account.ci_types.find_by(id: @id).label)
  			request.env["HTTP_REFERER"] = "/cmdb/ci_types/#{@id}/edit"
  			post :update, params: { id: @id, jsonData: json_data(name: @name) }
  			flash[:error] =~ /#{@name}/
  			response.should redirect_to "/cmdb/ci_types/#{@id}/edit"
  		end

      it 'should allow create multiple non-english field names in an asset type' do
        request.env['HTTP_REFERER'] = "/cmdb/ci_types/#{@id}/edit"
        asset_type = @account.ci_types.find(@id)
        field1 = asset_type.ci_type_fields.create({ name: "#{(Time.now.to_f * 1000000).to_i.to_s}", label: 'そうです', field_type: 'default_text'})
        post :update, params: { id: @id, jsonData: json_data(name: 'こんにちは') }
        field2 = asset_type.ci_type_fields.find_by(label: 'こんにちは')
        expect(field2).not_to be_nil
        field1.destroy
        field2.destroy
	end

			it 'should update the ci type date nested fields - create' do
				 level1_label = Faker::Lorem.characters(number: 30)
				 ci_type_id = @account.ci_types.find_by(ref_id: '115005000000000')
				 levels = [{ label: level1_label, level: 1, position: 7, type: 'date', action: 'edit'}]
				 post :update, params: { id: ci_type_id.id, jsonData: json_data(name: @name, field_type: 'nested_field', levels: levels, type: 'date') }
				 expect(@account.ci_type_fields.find_by(label: @name).levels[0][:label]).to eql(level1_label)
				 flash[:notice].should eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @account.ci_types.find_by(id: ci_type_id.id).label)
				 response.should redirect_to '/cmdb/ci_types'
			end

			# Lookup Fields
			context 'without itam asset custom lookup feature enabled' do
				it 'should render error when update the ci type with a new field of lookup type called ' do
					name = Faker::Lorem.characters(number: 50)
					ci_type = @account.ci_types.find_by(ref_id: Cmdb::CiType.consumable[:ref_id])
					post :update, params: { id: ci_type.id, jsonData: json_data(name: name, field_type: 'custom_lookup', levels: [], type: 'dropdown', field_options: nil) }
					error = 'This feature is not supported in your plan. Please change your plan to use it'
					expect(flash[:error]).to include(error)
				end
			end

			context 'with itam asset custom lookup feature enabled' do
				before(:each) do
					@account.enable_itam_asset_custom_lookup!
					@lf_ci_type = Cmdb::CiType.find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:mobile])
					@lf_label = Faker::Lorem.words(number: 2).join(' ')
					@lf_field_type = 'custom_lookup'
					@lf_type = 'dropdown'
					@lf_field_options = {"data_source": "3", "conditions": [{"name": "department_id", "operator": "is", "value": "5", "display_name": "HR"}]}
				end

				after(:each) do
					@account.clear_itam_asset_custom_lookup!
				end

				describe 'create a lookup field' do
					it 'should update the ci type with a new field of lookup type' do
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(name: @lf_label, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: nil) }
						expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
						expect(response).to redirect_to '/cmdb/ci_types'
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: @lf_label)
						expect(updated_ci_type_fields.size).to be 1
						lookup_field = updated_ci_type_fields.first
						expect(lookup_field.label).to eq @lf_label
						expect(lookup_field.field_type).to eq @lf_field_type
						expect(lookup_field.col_type).to eq @lf_type
						expect(lookup_field.column_name).to eq Cmdb::CiTypeField::LF_BIGINTEGER_FIELDS[0]
						expect(lookup_field.name).to eq "lf_#{@lf_label.split(' ').join('_')}_#{@lf_ci_type.id}"
						expect(lookup_field.api_name).to eq "#{@lf_ci_type.api_name}::lf_#{@lf_label.split(' ').join('_')}"
					end

					it 'should update the ci type with a new field of lookup type and standard objects data sources selected under field options' do
						field_options = {"data_source": "3", "conditions": [{"name": "department_id", "operator": "is", "value": "5", "display_name": "HR"}, {"name": "location_id", "operator": "is", "value": "2", "display_name": "US"}]}
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(name: @lf_label, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: field_options) }
						expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
						expect(response).to redirect_to '/cmdb/ci_types'
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: @lf_label)
						expect(updated_ci_type_fields.size).to be 1
						lookup_field = updated_ci_type_fields.first
						expect(lookup_field.field_options.deep_symbolize_keys).to eq field_options
					end

					it 'should update the ci type with a new field of lookup type of business objects data source' do
						bo_ds = "bo_1"
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(name: @lf_label, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: {"data_source": bo_ds, "conditions": []}) }
						expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
						expect(response).to redirect_to '/cmdb/ci_types'
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: @lf_label)
						expect(updated_ci_type_fields.size).to be 1
						lookup_field = updated_ci_type_fields.first
						expect(lookup_field.field_options.dig('bo_id')).to eq bo_ds.split('_').last.to_i
					end

					it 'should update the ci type with a seven new field of lookup types, and check for eighth create to throw error' do
						7.times do
							post :update, params: { id: @lf_ci_type.id, jsonData: json_data(name: Faker::Lorem.words(number: 2).join(' '), field_type: @lf_field_type, levels: [], type: @lf_type, field_options: nil) }
							expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
							expect(response).to redirect_to '/cmdb/ci_types'
						end
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(field_type: @lf_field_type, ci_type_id: @lf_ci_type.id).order(:id)
						expect(updated_ci_type_fields.size).to be 7
						lookup_field = updated_ci_type_fields.last
						expect(lookup_field.field_type).to eq @lf_field_type
						expect(lookup_field.column_name).to eq Cmdb::CiTypeField::LF_BIGINTEGER_FIELDS[6]

						# Creating new custom lookup field beyond 7, shall throw error
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(name: Faker::Lorem.words(number: 2).join(' '), field_type: @lf_field_type, levels: [], type: @lf_type, field_options: nil) }
						error = 'Fields limit reached'
						expect(flash[:error]).to include(error)
					end
				end

				describe 'update a lookup field' do
					it 'should update the ci type with a new field of lookup type and data sources selected under field options, and shall not update the data source later' do
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(name: @lf_label, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: nil) }
						expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
						expect(response).to redirect_to '/cmdb/ci_types'
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: @lf_label)
						expect(updated_ci_type_fields.size).to be 1
						field_options = {"data_source": "1", "conditions": []}
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(id: updated_ci_type_fields.first.id, name: @lf_label, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: field_options, action: 'edit') }
						error = 'Data Source cannot be edited'
						expect(flash[:error]).to include(error)
					end

					it 'should update the ci type with a new field of lookup type and data sources selected under field options and shall update the data source conditions later' do
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(name: @lf_label, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: @lf_field_options) }
						expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
						expect(response).to redirect_to '/cmdb/ci_types'
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: @lf_label)
						expect(updated_ci_type_fields.size).to be 1
						label2 = Faker::Lorem.words(number: 2).join(' ')
						field_options2 = {"data_source": "3", "conditions": [{"name": "department_id", "operator": "is", "value": "5", "display_name": "HR"}, {"name": "location_id", "operator": "is", "value": "2", "display_name": "US"}]}
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(id: updated_ci_type_fields.first.id, name: label2, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: field_options2, action: 'edit') }
						expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
						expect(response).to redirect_to '/cmdb/ci_types'
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: @lf_label)
						expect(updated_ci_type_fields.size).to be 0
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: label2)
						expect(updated_ci_type_fields.size).to be 1
						lookup_field = updated_ci_type_fields.first
						expect(lookup_field.field_options[:conditions].size).to eq 2
					end
				end

				describe 'delete a lookup field' do
					it 'should delete the ci type with a field of lookup type' do
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(name: @lf_label, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: @lf_field_options) }
						expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
						expect(response).to redirect_to '/cmdb/ci_types'
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: @lf_label)
						expect(updated_ci_type_fields.size).to be 1
						lookup_field = updated_ci_type_fields.first
						post :update, params: { id: @lf_ci_type.id, jsonData: json_data(id: lookup_field.id, name: @lf_label, field_type: @lf_field_type, levels: [], type: @lf_type, field_options: @lf_field_options, action: 'delete') }
						expect(flash[:notice]).to eql I18n.t('cmdb.ci_type.update_success', ci_type_name: @lf_ci_type.label)
						expect(response).to redirect_to '/cmdb/ci_types'
						updated_ci_type_fields = @lf_ci_type.ci_type_fields.where(label: @lf_label)
						expect(updated_ci_type_fields.size).to be 0
					end
				end
			end
  	end

  	describe	"#asset association fields" do

  		before_all do
	  		::Config.destroy_ticket_asset_fields!
	  	end

			it "deleting a CI type fields should remove the configured asset association for ticket " do
				::Config.destroy_ticket_asset_fields!
				ci_type_field = create_ci_type_field
				fields = ['name', 'department_name', ci_type_field.id]
				config = create_asset_association_config('ticket', fields).config[:asset_association_fields]
				type_field_id = config.map { |f| f[:type_field_id] }.compact
				ci_type_field.destroy
				Account.current.configs.ticket_asset_fields&.config&.dig(:asset_association_fields).select { |f| type_field_id.include?f[:type_field_id] }.should eql []
			end

			it "deleting a CI type fields should remove the configured asset association for change " do
				ci_type_field = create_ci_type_field
				fields = ['name', 'department_name', ci_type_field.id]
				config = create_asset_association_config('change', fields).config[:asset_association_fields]
				type_field_id = config.map { |f| f[:type_field_id] }.compact
				ci_type_field.destroy
				Account.current.configs.change_asset_fields&.config&.dig(:asset_association_fields).select { |f| type_field_id.include?f[:type_field_id] }.should eql []
			end
		end

		def json_data(name: nil, field_type: 'custom_text', levels: [], action: 'create', id: nil, account_id: nil, type: 'text', field_options: nil)
			json_data = []
			ci_type_field = { id: id, field_type: field_type, label: name, description: '', active: true, required: false, choices: [], levels: levels, action: action}
			ci_type_field[:account_id] = account_id if account_id
			ci_type_field[:type] = type
			ci_type_field[:field_options] = field_options
			json_data.push(ci_type_field).to_json
		end

  	#index action => deadcode
  	#show action => deadcode
end
