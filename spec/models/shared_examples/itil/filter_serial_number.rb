shared_examples_for :FilterSerialNumber do

	Cmdb::Client::SerialNumberHandler::INVALID_SERIAL_NUMBERS.each do |serial_number|

		context "when serial is #{serial_number}" do 

			it "should nullify serial_number" do
				module_object = FactoryBot.build(factory, :serial_number => serial_number)
				module_object.save.should be true
				module_object.serial_number.should be_nil
			end

		end

	end

	context "when serial_number is valid serial number" do 

		it "should save serial_number" do 
			valid_serial_number = "#{Cmdb::Client::SerialNumberHandler::INVALID_SERIAL_NUMBERS.first}-#{SecureRandom.uuid}"
			module_object = FactoryBot.build(factory, :serial_number => valid_serial_number)
			module_object.save.should be true
			module_object.serial_number.should be_eql valid_serial_number
		end

	end

end
