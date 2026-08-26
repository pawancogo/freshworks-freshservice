shared_examples_for :ObserverActions do

	let (:rule_type) { get_observer_rule_type(module_name) }
	let (:module_association) { module_name.eql?("ticket") ? "all_observer_rules" : "all_#{module_name}_observer_rules" }

	describe "CRUD OPERATIONS" do

		it "new" do
			get :new
			expect(response).to be_successful_with_body(/#{I18n.t('admin.observer_rules.info_rule',:module => module_name.capitalize)}/)
			response.should render_template "itil/observer_rules/new"
		end

		it "index" do
			get :index
			expect(response).to be_successful
			response.should render_template "itil/#{module_name}_observer/index"
		end

		it "edit" do
			get :edit, :id => observer_rule.id
			expect(response).to be_successful        
			response.should render_template "itil/observer_rules/edit"
		end

		describe "create" do

			context "when data is valid" do 

				it "success" do
					post :create , (va_params = test_observer_va_params(module_name, :rule_type => rule_type))
					@account.send(module_association).find_by(name: va_params[:va_rule][:name]).should_not be_nil
				end

				it "success with nested rules" do
					post :create , (va_params = test_observer_va_params_with_nested_rule(module_name, :rule_type => rule_type))
					@account.send(module_association).find_by(name: va_params[:va_rule][:name]).should_not be_nil
				end

				it "success with subcondition" do
					post :create , (va_params = test_observer_va_params_with_sub_condition(module_name, :rule_type => rule_type))
					@account.send(module_association).find_by(name: va_params[:va_rule][:name]).should_not be_nil
				end

			end

			context "when data is invalid" do

				it "failure" do
					post :create , (va_params = test_observer_va_params(module_name,:rule_type => rule_type).except!(:event, :event_data))
					@account.send(module_association).find_by(name: va_params[:va_rule][:name]).should be_nil
					expect(response).to be_successful
					response.should render_template "itil/observer_rules/new"
				end
			end

		end

		describe "update" do

			context "when data is valid" do 

				it "success" do
					va_params = test_observer_va_params(module_name, :rule_type => rule_type, :action_data => [{:name=>"status", :value=>"6"}])
					va_params[:id] = observer_rule.id
					put :update, va_params
					@account.send(module_association).find_by(id: observer_rule.id).action_data.should_not be_eql(observer_rule.action_data)
				end

			end

			context "when data is invalid" do 

				it "failure" do
					va_params = test_observer_va_params(module_name, :rule_type => rule_type, :action_data => [{:name=>"status", :value=>"6"}])
					va_params[:id] = observer_rule.id 
					put :update, va_params.except!(:event, :event_data)
					@account.send(module_association).find_by(id: observer_rule.id).name.should be_eql(observer_rule.name)
					expect(response).to be_successful
					response.should render_template "itil/observer_rules/edit"
				end

			end

		end

		it "delete" do
			delete_observer_id = send("create_#{module_name}_observer_rule",{:account_id => @account.id}).id
			delete :destroy, { :id => delete_observer_id }
			@account.send(module_association).find_by(id: delete_observer_id).should be_nil
		end

	end


	describe "Other actions" do

		describe "#clone" do

			it "should clone the rule" do 
				get :clone_rule, :id => observer_rule.id
				response.should render_template "itil/observer_rules/clone_rule"
				(observer_rule.id == assigns(:va_rule).id).should be_truthy
				(observer_rule.action_data == assigns(:va_rule).action_data).should be_truthy
				(observer_rule.filter_data == assigns(:va_rule).filter_data).should be_truthy
			end
		end

		describe "#reorder" do 
			context "when the format is html" do
				it "should reorder" do
					3.times { send("create_#{module_name}_observer_rule",{:account_id => @account.id}) }
					@scoper = @account.send(module_association)
					request_params = @params || {}
					reorder_hash = get_reorder_hash @scoper
					request_params[:reorderlist] = reorder_hash.to_json 
					request_params[:format] = @format || 'html'
					put :reorder, request_params
					@scoper.reload.each { |obj| obj.position.should be_eql reorder_hash[obj.id] }	
				end
			end
		end

	end

end