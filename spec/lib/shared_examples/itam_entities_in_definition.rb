# frozen_string_literal: true
RSpec.shared_examples 'ItamEntitiesInDefinition' do |module_name|

  context 'When flag is disabled' do

    before(:each) do
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(false)
      allow_any_instance_of(Account).to receive(:features_included?).and_call_original
      allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
    end

    describe '#filter_def' do

      it 'should not return filter defs applicable for d42 world' do
        filters_def = {}

        wf_automation_obj.send(:"#{module_name}_filters_def", filters_def)

        filters_def = filters_def[module_name].collect { |f| f[:name] }
        not_expected_filters = [:associated_d42_asset_ids, :associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_business_service_ids]
        not_expected_filters += [:impacted_d42_business_service_ids] if module_name.eql?(:change)
        expect(not_expected_filters.none? { |e| filters_def.include?(e) }).to be(true)
      end

    end

    describe '#readers_def' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('Dummy')

      end

      it 'should not return advanced itam entities in reader def choices' do
        readers_hash = {}
        wf_automation_obj.send(:"#{module_name}_readers_def", readers_hash)
        not_expected_keys = [:associated_d42_asset_ids, :associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_business_service_ids]
        not_expected_keys += [:impacted_d42_business_service_ids] if module_name.eql?(:change)
        expect(not_expected_keys.none? { |e| readers_hash[:"#{module_name}_fields"][:choices].key?(e) }).to be(true)
        expect(not_expected_keys.none? { |e| readers_hash[:"#{module_name}_fields"][:domtype][:NUMBER].include?(e.to_s) }).to be(true)
        expect(not_expected_keys.none? { |e| readers_hash[:"#{module_name}_fields"][:domtype][:RELATIONSHIP].include?(e.to_s) }).to be(true)
        expect(not_expected_keys.none? { |e| readers_hash[:"#{module_name}_fields"][:domtype][:AUTO_COMPLETE].include?(e.to_s) }).to be(true)
      end

    end

  end

  context 'when flag is enabled' do

    before(:each) do
      allow(Account.current).to receive(:itam_powered_from_device42?).and_return(true)
    end

    describe '#filter_def' do

      context "in global workspace" do

        before do
          allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).and_call_original
          allow_any_instance_of(Account).to receive(:features_included?).with(:default_category).and_return(false)
          allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(true)
          allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
        end

        it 'should not return asset/device/resource/bs filter defs' do
          filters_def = {}

          wf_automation_obj.send(:"#{module_name}_filters_def", filters_def)

          filters_def = filters_def[module_name].collect { |f| f[:name] }
          not_expected_filters = [:associated_d42_asset_ids, :associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_business_service_ids]
          expect(not_expected_filters.none? { |e| filters_def.include?(e) }).to be(true)
        end

        if module_name.eql?(:change)
          it 'should return impacted business service def for change' do
            filters_def = {}

            wf_automation_obj.send(:"#{module_name}_filters_def", filters_def)

            filters_def = filters_def[module_name].collect { |f| f[:name] }
            expect(filters_def.any? { |f| f == :impacted_d42_business_service_ids }).to be(true)
          end
        end

      end

      context 'non global workspace' do

        before do
          allow_any_instance_of(Workspace).to receive(:global_workspace?).and_return(false)
        end

        context 'with cmdb_feature' do

          before(:each) do
            allow_any_instance_of(Account).to receive(:features_included?).and_call_original
            allow_any_instance_of(Account).to receive(:features_included?).with(:hardware_asset_management).and_return(true)
          end

          it 'should return all applicable filters_def for d42 world' do
            filters_def = {}

            wf_automation_obj.send(:"#{module_name}_filters_def", filters_def)

            filters_def = filters_def[module_name].collect { |f| f[:name] }
            expected_filters = [:associated_d42_asset_ids, :associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_business_service_ids]
            expected_filters += [:impacted_d42_business_service_ids] if module_name.eql?(:change)
            expect(expected_filters.all? { |e| filters_def.include?(e) }).to be(true)
          end
        end

        context 'with no cmdb_feature' do

          it 'return not asset/device/resource/bs filter defs' do
            allow_any_instance_of(Account).to receive(:features_included?).and_call_original
            allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)
            filters_def = {}

            wf_automation_obj.send(:"#{module_name}_filters_def", filters_def)

            filters_def = filters_def[module_name].collect { |f| f[:name] }
            not_expected_filters = [:associated_d42_asset_ids, :associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_business_service_ids]
            expect(not_expected_filters.none? { |e| filters_def.include?(e) }).to be(true)
          end

        end

      end

    end

    describe '#readers_def' do

      before(:each) do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:cmdb).and_return(false)
        allow(wf_automation_obj).to receive(:msp_content_change).and_return('Dummy')

      end

      it 'should return advanced itam entities in readers def choices' do
        readers_hash = {}
        wf_automation_obj.send(:"#{module_name}_readers_def", readers_hash)
        expected_keys = [:associated_d42_asset_ids, :associated_d42_device_ids, :associated_d42_resource_ids, :associated_d42_business_service_ids]
        expected_keys += [:impacted_d42_business_service_ids] if module_name.eql?(:change)
        expect(expected_keys.all? { |e| readers_hash[:"#{module_name}_fields"][:choices].key?(e) }).to be(true)
        expect(expected_keys.all? { |e| readers_hash[:"#{module_name}_fields"][:domtype][:NUMBER].include?(e.to_s) }).to be(true)
        expect(expected_keys.all? { |e| readers_hash[:"#{module_name}_fields"][:domtype][:RELATIONSHIP].include?(e.to_s) }).to be(true)
        expect(expected_keys.all? { |e| readers_hash[:"#{module_name}_fields"][:domtype][:AUTO_COMPLETE].include?(e.to_s) }).to be(true)
      end

    end

  end

end
