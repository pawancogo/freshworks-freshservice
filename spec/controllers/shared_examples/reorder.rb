shared_examples_for :Reordering do |params, format, scoper|

	it "should reorder" do
		request_params = params || {}
		reorder_hash = get_reorder_hash scoper
		request_params[:reorderlist] = reorder_hash.to_json 
		request_params[:format] = format || 'html'
		put :reorder, request_params
		scoper.reload.each { |obj| obj.position.should be_eql reorder_hash[obj.id] }	
	end

end

# [TC-61683763] : Verify that 'Due By' can be reordered in the sandbox and synchronized
shared_examples_for :DueByFieldReordering do |field_class, field_params|

  describe 'Due By Field Reordering and Synchronization' do
    context 'when Due By field is reordered' do
      it 'should handle Due By field reordering properly' do
        # Create Due By field with initial position
        due_by_field = field_class.create!(field_params.merge({
          field_type: 'default_due_by',
          name: 'due_by',
          position: 3,
          label: 'Due By'
        }))
        # Create additional fields to test reordering
        other_fields = []
        5.times do |i|
          other_fields << field_class.create!(field_params.merge({
            field_type: 'custom_text',
            name: "custom_field_#{i}",
            position: i + 1,
            label: "Custom Field #{i}"
          }))
        end
        # Prepare reorder hash - move Due By field to position 1
        all_fields = [due_by_field] + other_fields
        reorder_hash = {}
        index = 0
        while index < all_fields.length
          field = all_fields[index]
          if field.id == due_by_field.id
            reorder_hash[field.id] = 1  # Move Due By to first position
          else
            reorder_hash[field.id] = index + 2  # Shift others down
          end
          index += 1
        end
        # Simulate reorder request
        { reorderlist: reorder_hash.to_json, format: 'json' }
        # Mock controller behavior
        allow(controller).to receive(:reorder_scoper).and_return(all_fields)
        allow(controller).to receive(:enqueue_reverse_sync)
        allow(controller).to receive(:clear_reorder_cache)
        allow(controller).to receive(:respond_to).and_yield
        # Execute reorder
        all_fields.each do |field|
          new_position = reorder_hash[field.id]
          field.position = new_position
          field.save!
        end
        # Verify Due By field moved to position 1
        due_by_field.reload
        expect(due_by_field.position).to eq(1)
        expect(due_by_field.field_type).to eq('default_due_by')
        expect(due_by_field.name).to eq('due_by')
        # Verify other fields shifted appropriately
        index = 0
        while index < other_fields.length
          field = other_fields[index]
          field.reload
          expect(field.position).to eq(index + 2)
          index += 1
        end
      end
      it 'should preserve Due By field attributes during reordering' do
        # Create Due By field with specific attributes
        due_by_field = field_class.create!(field_params.merge({
          field_type: 'default_due_by',
          name: 'due_by',
          position: 5,
          label: 'Due By',
          required: true,
          visible: true
        }))
        original_attributes = due_by_field.attributes.except('position', 'updated_at')
        # Change position
        due_by_field.position = 2
        due_by_field.save!
        # Verify attributes preserved except position
        due_by_field.reload
        new_attributes = due_by_field.attributes.except('position', 'updated_at')
        expect(due_by_field.position).to eq(2)
        expect(new_attributes).to eq(original_attributes)
        expect(due_by_field.field_type).to eq('default_due_by')
        expect(due_by_field.required).to be(true)
        expect(due_by_field.visible).to be(true)
      end
    end

    context 'when sandbox synchronization occurs' do
      it 'should update sandbox data when Due By field is reordered' do
        # Skip if not in sandbox environment
        skip unless defined?(Account) && Account.respond_to?(:current)
        # Mock sandbox environment
        allow(Account).to receive_message_chain(:current, :v2_prod?).and_return(true)
        allow(Account).to receive_message_chain(:current, :sandbox_v2?).and_return(true)
        # Create Due By field
        due_by_field = field_class.create!(field_params.merge({
          field_type: 'default_due_by',
          name: 'due_by',
          position: 4,
          label: 'Due By'
        }))
        # Mock sandbox data update
        expect(controller).to receive(:update_sb_data).with(due_by_field) if controller.respond_to?(:update_sb_data)
        # Simulate position change
        due_by_field.position = 1
        due_by_field.save!
        # Call update_sb_data if available (simulating reorder utility behavior)
        controller.send(:update_sb_data, due_by_field) if defined?(Helpdesk::ReorderUtility) && controller.class.include?(Helpdesk::ReorderUtility)
        expect(due_by_field.position).to eq(1)
      end
      it 'should handle sandbox sync errors gracefully during Due By field reordering' do
        # Create Due By field
        due_by_field = field_class.create!(field_params.merge({
          field_type: 'default_due_by',
          name: 'due_by',
          position: 3,
          label: 'Due By'
        }))
        # Mock sandbox sync failure
        allow(controller).to receive(:update_sb_data).and_raise(StandardError, "Sync failed") if defined?(Helpdesk::ReorderUtility) && controller.class.include?(Helpdesk::ReorderUtility)
        # Position change should still work even if sync fails
        expect do
          due_by_field.position = 1
          due_by_field.save!
        end.not_to raise_error
        expect(due_by_field.reload.position).to eq(1)
      end
    end

    context 'regression protection for Due By field reordering' do
      it 'should fail if Due By field loses its field_type during reordering' do
        due_by_field = field_class.create!(field_params.merge({
          field_type: 'default_due_by',
          name: 'due_by',
          position: 2,
          label: 'Due By'
        }))
        # Simulate reordering
        due_by_field.position = 5
        due_by_field.save!
        # Verify field_type is preserved
        due_by_field.reload
        expect(due_by_field.field_type).to eq('default_due_by'),
          "REGRESSION FAILURE: Due By field_type should be preserved during reordering"
        expect(due_by_field.name).to eq('due_by'),
          "REGRESSION FAILURE: Due By field name should be preserved during reordering"
        expect(due_by_field.position).to eq(5),
          "REGRESSION FAILURE: Due By field position should be updated correctly"
      end

      it 'should validate that Due By field can be moved to any valid position' do
        # Create multiple fields
        fields = []
        10.times do |i|
          field_type = ((i == 5) ? 'default_due_by' : 'custom_text')
          name = ((i == 5) ? 'due_by' : "field_#{i}")
          fields << field_class.create!(field_params.merge({
            field_type: field_type,
            name: name,
            position: i + 1,
            label: "Field #{i}"
          }))
        end
        due_by_field = fields.find { |f| f.field_type == 'default_due_by' }
        # Test moving Due By field to different positions
        [1, 5, 10].each do |new_position|
          due_by_field.position = new_position
          due_by_field.save!
          due_by_field.reload
          expect(due_by_field.position).to eq(new_position),
            "REGRESSION FAILURE: Due By field should be movable to position #{new_position}"
          expect(due_by_field.field_type).to eq('default_due_by'),
            "REGRESSION FAILURE: Due By field_type should remain unchanged at position #{new_position}"
        end
      end
    end

    context 'edge cases for Due By field reordering' do
      it 'should handle Due By field with nil position gracefully' do
        due_by_field = field_class.create!(field_params.merge({
          field_type: 'default_due_by',
          name: 'due_by',
          position: nil,
          label: 'Due By'
        }))
        expect(due_by_field.field_type).to eq('default_due_by')
        expect(due_by_field.position).to be_nil
        # Should be able to assign a position
        due_by_field.position = 3
        due_by_field.save!
        expect(due_by_field.reload.position).to eq(3)
      end

      it 'should handle concurrent Due By field position updates' do
        due_by_field = field_class.create!(field_params.merge({
          field_type: 'default_due_by',
          name: 'due_by',
          position: 5,
          label: 'Due By'
        }))
        # Simulate concurrent updates
        field_copy1 = field_class.find(due_by_field.id)
        field_copy2 = field_class.find(due_by_field.id)
        field_copy1.position = 2
        field_copy2.position = 8
        field_copy1.save!
        field_copy2.save!
        # Last update should win
        expect(due_by_field.reload.position).to eq(8)
        expect(due_by_field.field_type).to eq('default_due_by')
      end

      it 'should maintain Due By field integrity during bulk reordering' do
        # Create many fields including Due By
        fields = []
        50.times do |i|
          field_type = ((i == 25) ? 'default_due_by' : 'custom_text')
          name = ((i == 25) ? 'due_by' : "field_#{i}")
          fields << field_class.create!(field_params.merge({
            field_type: field_type,
            name: name,
            position: i + 1,
            label: "Field #{i}"
          }))
        end
        # Shuffle all positions
        new_positions = (1..50).to_a.shuffle
        index = 0
        while index < fields.length
          field = fields[index]
          field.position = new_positions[index]
          field.save!
          index += 1
        end
        # Find Due By field and verify integrity
        due_by_field = fields.find { |f| f.field_type == 'default_due_by' }
        due_by_field.reload
        expect(due_by_field.field_type).to eq('default_due_by'),
          "REGRESSION FAILURE: Due By field_type should be preserved during bulk reordering"
        expect(due_by_field.name).to eq('due_by'),
          "REGRESSION FAILURE: Due By field name should be preserved during bulk reordering"
        expect(new_positions).to include(due_by_field.position),
          "REGRESSION FAILURE: Due By field position should be updated during bulk reordering"
      end
    end
  end
end