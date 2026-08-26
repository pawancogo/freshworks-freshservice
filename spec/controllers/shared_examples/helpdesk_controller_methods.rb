shared_examples_for :HelpdeskControllerMethodsActions do |data|

	supported_helpdesk_actions = data[:supported_helpdesk_actions]
	supported_helpdesk_actions.each { |action,_| instance_variable_set("@#{action.to_s}", true) }
	let(:field) { @identifier.eql?(:body_html) ? "body" : "#{@identifier}"  }

	if @create

		supported_helpdesk_actions[:create].each do |format|

			describe "#create" do 

				context "when data is valid" do 
					it "should create a new record" do
						(c_params = create_helpdesk_params)[:format] = format.to_s
						post :create, params: c_params
						notice = I18n.t(:"flash.general.create.success", :human_name => @cname.humanize.downcase)
						flash[:notice].should =~ /#{notice}/
						send("create_#{format.to_s}", true)
					end
				end

				context "when data is not valid" do

					it "should not create" do
						allow_any_instance_of(Itil::Product).to receive(:save).and_return(false)
						error = 'cannot be blank'
            allow_any_instance_of(Itil::Product).to receive(:errors).and_return(
							ActiveModel::Errors.new(Itil::Product.new).tap { |e| e.add(:name, error) })
						(c_params = create_helpdesk_params)[:format] = format.to_s
						post :create, params: c_params
						send("create_#{format.to_s}", false)
					end

				end

				def create_html(success)
					if success
						created_object = @scoper.reload.find_by( field => create_helpdesk_params[@nscname.to_sym][@identifier])
						created_object.should_not be_nil
						response.should redirect_to (if create_helpdesk_params[:redirect_to] 
							create_helpdesk_params[:redirect_to]
						else
							# (data[:item_url] || controller.url_for(created_object))
							 (controller.url_for(created_object))
						end)
					else
						response.body.should =~ /Name cannot be blank/
						response.should render_template "#{@path}/new"
					end
				end

				def create_js(success)
					if success
						response.should render_template "#{@path}/create"
						@scoper.reload.find_by( field => create_helpdesk_params[@nscname.to_sym][@identifier]).should_not be_nil
					else
						result = parse_json(response)
						error = 'cannot be blank'
						result["errors"].first.should include error
					end
				end

				#Need to add other formats, when it is used

			end

		end

	end

	if @update

		data[:supported_helpdesk_actions][:update].each do |format|

			describe "#update" do

				context "when data is valid" do

					it "should update a record" do
						(u_params = update_helpdesk_params)[:format] = format.to_s
						post :update, params: u_params
						notice = I18n.t(:"flash.general.update.success", :human_name => @cname.humanize.downcase)
						flash[:notice].should =~ /#{notice}/
						send("update_#{format.to_s}", true)
					end

				end

				context "when data is not valid" do

					it "should not update and render edit page" do
						allow_any_instance_of(Itil::Product).to receive(:update).and_return(false)
						(u_params = update_helpdesk_params)[:format] = format.to_s
						put :update , params: u_params
						send("update_#{format.to_s}", false) 
					end 
				end

				def update_html(success)
					if success
						response.should redirect_to "/#{@path}/#{update_helpdesk_params[:id]}"
						@scoper.reload.find_by( field => update_helpdesk_params[@nscname.to_sym][@identifier])
					else
						response.should render_template "#{@path}/edit"
					end
				end

				def update_js(success)
					if success
						response.should render_template "#{@path}/update"
						@scoper.reload.find_by(id: update_helpdesk_params[:id]).should_not be_nil
					else
						response.should render_template "#{@path}/edit"
					end
				end
			end

		end

	end

	#TODO: Not used so far. So haven't implemented the actions
	if @destroy

		describe "#destroy" do

			context "when single item is destroyed" do 
				
				it "should destroy single item" do
					@request.env['HTTP_REFERER'] = root_url
					delete :destroy, params: { :id => item.id }
					if(item.respond_to? :deleted)
						item.reload.deleted.should be true
					else
						#need to check deleted
					end
				end

			end

			context "when multiple items are destroyed" do

				it "should destroy multiple items" do
					@request.env['HTTP_REFERER'] = root_url
					delete :destroy, params: { :ids => items.collect(&:id) }
					if(items.respond_to? :deleted)
						items.each {|item| item.reload.deleted.should be true}
					else
						#need to check the items are not present
					end
					response.should redirect_to root_url
				end 

			end

		end

	end

	if @restore

		describe "#restore" do

			context "when single item is destroyed" do 
				
				it "should destroy single item" do
					put :restore, params: { :id => item.id }
					item.reload.deleted.should be false
				end

			end

			context "when multiple items are destroyed" do

				it "should destroy multiple items" do
					put :restore, params: { :ids => items.collect(&:id) }
					items.each {|item| item.reload.deleted.should be false}
				end 

			end 
		end

	end

	if @autocomplete

		describe "#autocomplete" do

			it "should load autocomplete values" do
				get :autocomplete, params: { :v => "#{send(@object).send(@autocomplete_field)}" }, :format => 'json'
				result = parse_json(response)
				expected_result = result["results"].first["value"] == send(@object).send(@autocomplete_field)
			end

		end

	end

end