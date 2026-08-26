shared_examples_for :VARules do
	#TODO: Have to write common shared example for observer and dispatch'r va rules. Should DRY it up.
	#Need to cover all edge and negative cases. 
	let(:rule_type) { get_observer_rule_type(module_type) }
	let(:module_association) { module_type.eql?("ticket") ? "va_rules" : "#{module_type}_va_rules" }

	describe "#index" do

		it "should render va_rule index" do
			5.times { send("create_#{module_type}_va_rule", :account_id => @account.id) }
			get :index, :module_type => module_type
			va_rules = (module_type == "ticket") ? @account.all_va_rules : @account.send("all_#{module_type}_va_rules")
			assigns[:va_rules].should == va_rules
			response.should render_template "itil/#{module_type}_va/index"
			va_rules.each {|va_rule| response.body.should =~ /#{va_rule.description}/ } 
		end

	end

	describe "#new" do

		it "should render new va_rule" do
			get :new, :module_type => module_type
			assigns[:va_rule].should_not be_nil
			assigns[:va_rule].match_type.to_sym.should == :all
			response.should render_template "itil/va_rules/new"
		end

	end

	describe "#edit" do

		it "should render va_rule edit page" do
			get :edit, :id => va_rule.id,:module_type => module_type
			assigns[:filter_input].should == ActiveSupport::JSON.encode(va_rule.filter_data)
			assigns[:action_input].should == ActiveSupport::JSON.encode(va_rule.action_data)
			response.should render_template "itil/va_rules/edit"
		end

	end

	describe "#create" do

		it "should create va_rule" do
			post :create , (va_params = test_va_rules_params(module_type, :rule_type => rule_type))
			@account.send(module_association).find_by(name: va_params[:va_rule][:name]).should_not be_nil
			response.should redirect_to itil_va_rules_path(:anchor => "#{module_type}_rules")
		end

		it "should create va_rule with subcondition" do
			post :create , (va_params = test_va_rule_with_sub_condition(module_type, :rule_type => rule_type))
			@account.send(module_association).find_by(name: va_params[:va_rule][:name]).should_not be_nil
			response.should redirect_to itil_va_rules_path(:anchor => "#{module_type}_rules")
    end

		it "should create va_rule with nested rule" do
			post :create , (va_params = test_va_rule_with_nested_rule(module_type, :rule_type => rule_type))
			@account.send(module_association).find_by(name: va_params[:va_rule][:name]).should_not be_nil
			response.should redirect_to itil_va_rules_path(:anchor => "#{module_type}_rules")
		end
	end

	describe "#update" do

		it "should update va_rule" do
			va_params = test_va_rules_params(module_type, :rule_type => rule_type, 
				:action_data => [{:name=>"status", :value=>"6"}], 
				:id => va_rule.id)
			put :update, va_params
			@account.send(module_association).find_by(id: va_rule.id).action_data.should_not be_eql(va_rule.action_data)
		end

	end

	describe "#clone_rule" do

		it "should clone va_rule" do
			get :clone_rule, :id => va_rule.id, :module_type => module_type 
			assigns[:filter_input].should == ActiveSupport::JSON.encode(va_rule.filter_data)
			assigns[:action_input].should == ActiveSupport::JSON.encode(va_rule.action_data)
			(va_rule.id == assigns(:va_rule).id).should be_truthy
			(va_rule.action_data == assigns(:va_rule).action_data).should be_truthy
			(va_rule.filter_data == assigns(:va_rule).filter_data).should be_truthy
			response.should render_template "itil/va_rules/clone_rule"
		end

	end

	describe "#activate_deactivate" do

		it "should activate va_rule" do
	     	put :activate_deactivate, :id => va_rule.id, :itil_va_rule => { :active => "1" }, :module_type => module_type
	     	notice = I18n.t("flash.general.activation.success", :human_name => "#{module_type.capitalize} Dispatcher Rule")
	     	flash[:notice].should =~ /#{notice}/
	     	response.should redirect_to itil_va_rules_path(:anchor => "#{module_type}_rules")
		end

	end

	describe "#reorder" do 
		context "when the format is html" do
			it "should reorder" do
				3.times { send("create_#{module_type}_va_rule",{:account_id => @account.id}) }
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