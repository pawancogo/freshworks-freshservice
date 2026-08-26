shared_examples_for :ItilFilter do

	describe "#save_filter" do

	end

	describe "#update_filter" do

	end

	describe "#delete_filter" do

		it "should delete itil filter index" do
			filter = create_itil_filter(mod, Itil::ItilModuleHelper::PARAMS1.merge(:wf_model => "Itil::#{mod.capitalize}"))
			delete :delete_filter, params: { :id => filter.id, :mod => "#{mod}" }
			expect { filter.reload }.to raise_error(ActiveRecord::RecordNotFound)
			flash[:notice].should be_eql(I18n.t(:'flash.filter.delete_success'))
		end

	end
	
	private
  
    def scoper
      @account.send("#{mod}_filters")
    end
end