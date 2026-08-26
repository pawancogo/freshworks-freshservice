# frozen_string_literal: true

require 'rspec'

RSpec.describe ClientWorkspaceStrategy, type: :model do

  let(:workspace) { @account.workspaces.primary_workspace }

  before_all do
    workspace_form_setup
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:msp?).and_return(true)
    allow_any_instance_of(Account).to receive(:mode).and_return('msp')
    @location = Cmdb::Location.create(name: Faker::Name.name, workspace_id: workspace.display_id) # should create workspace_id
  end

  def workspace_form_setup
    @account.workspace_form.destroy if @account.workspace_form
    @workspace_form = @account.build_workspace_form(name: 'Workspace Form'.freeze, fields: FormService::ClientFields.get_default_fields)
    @workspace_form.save!
  end

  describe 'associations' do
    it { should belong_to(:workspace).class_name('Client').with_primary_key(:display_id) }
  end

  describe '#location_id' do

    it 'returns the location_id from meta_data' do
      allow(workspace).to receive(:custom_form).and_return(@workspace_form)
      client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: { 'location_id' => @location.id }, strategy_type: 2)
      expect(client_workspace_strategy.location_id).to(eq(@location.id))
    end

    it 'returns nil location_id from meta_data' do
      allow(workspace).to receive(:custom_form).and_return(@workspace_form)
      client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: {}, strategy_type: 2)
      expect(client_workspace_strategy.location_id).to(be_nil)
    end
  end

  describe '#location' do

    it 'returns the associated location if location_id exists and matches workspace' do
      allow(workspace).to receive(:custom_form).and_return(@workspace_form)
      client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: { 'location_id' => @location.id }, strategy_type: 2)
      expect(client_workspace_strategy.location).to(eq(@location))
    end

    it 'returns the empty if location_id does not exist' do
      allow(workspace).to receive(:custom_form).and_return(@workspace_form)
      client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: {}, strategy_type: 2)
      expect(client_workspace_strategy.location).to(be_nil)
    end
  end

  describe 'callbacks' do

    describe 'before_create :save_location' do

      it 'returns the location_id from meta_data' do
        allow(workspace).to receive(:custom_form).and_return(@workspace_form)
        client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: { 'location_id' => @location.id }, strategy_type: 2)
        client_workspace_strategy.save
        client_workspace_strategy.reload
        expect(client_workspace_strategy.location_id).to(eq(@location.id))
      end

      context 'when location_attributes are provided' do
        it 'creates a new location and saves its ID in meta_data' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          location_attributes = { name: Faker::Name.name }
          client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, location_attributes: location_attributes, meta_data: {}, strategy_type: 2)
          expect { client_workspace_strategy.save }.to(change(Cmdb::Location, :count).by(1))
          client_workspace_strategy.reload
          expect(client_workspace_strategy.location_id).to(eq(Cmdb::Location.last.id))
        end
      end

      context 'when location_attributes are invalid' do
        let(:invalid_location_attributes) { { name: nil } }

        it 'adds errors if location creation fails' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, location_attributes: invalid_location_attributes, meta_data: {}, strategy_type: 2)
          expect(client_workspace_strategy.save).to(be_falsey)
          expect(client_workspace_strategy.errors).not_to(be_empty)
          expect(client_workspace_strategy.errors[:base]).to(include("Location: Name can't be blank"))
        end

        it 'aborts save if location creation fails' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          expect do
            allow_any_instance_of(Cmdb::Location).to receive(:persisted?).and_return(false)
            client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, location_attributes: invalid_location_attributes, meta_data: {}, strategy_type: 2)
            client_workspace_strategy.save!
          end.to raise_error(ActiveRecord::RecordInvalid)
        end
      end

      context 'when location is invalid' do
        it 'adds error and raises rollback' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          invalid_location = Cmdb::Location.new
          invalid_location.valid? # trigger validations

          client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: {}, strategy_type: 2)
          allow(client_workspace_strategy).to receive(:location).and_return(invalid_location)

          expect { client_workspace_strategy.send(:save_location) }.to raise_error(ActiveRecord::Rollback)
          expect(client_workspace_strategy.errors[:base].join).to include("Location: Name can't be blank")
        end
      end

      context 'when location is already persisted' do
        it 'does nothing' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: { 'location_id' => @location.id }, strategy_type: 2)
          expect { client_workspace_strategy.send(:save_location) }.not_to raise_error
          expect(client_workspace_strategy.errors).to be_empty
        end
      end

      context 'when location save fails' do
        it 'adds error and raises rollback' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          new_location = Cmdb::Location.new(name: Faker::Name.name)
          allow(new_location).to receive(:save).and_return(false)
          allow(new_location).to receive(:invalid?).and_return(false)
          allow(new_location).to receive(:persisted?).and_return(false)

          error_messages = double('error_messages')
          allow(error_messages).to receive(:full_messages).and_return(['Save failed'])
          allow(error_messages).to receive(:clear).and_return([])
          allow(error_messages).to receive(:empty?).and_return(false)
          allow(new_location).to receive(:errors).and_return(error_messages)

          client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: {}, strategy_type: 2)
          allow(client_workspace_strategy).to receive(:location).and_return(new_location)
          client_workspace_strategy.save
          expect(client_workspace_strategy.errors[:base]).to include('Location: Save failed')
        end
      end
    end

    context 'when location saves successfully' do

      it 'sets the location_id in meta_data' do
        allow(workspace).to receive(:custom_form).and_return(@workspace_form)
        new_location = Cmdb::Location.new(name: Faker::Name.name)
        client_workspace_strategy = ClientWorkspaceStrategy.new(
          account_id: @account.id,
          workspace_id: workspace.display_id,
          location_attributes: { name: new_location.name },
          meta_data: {},
          strategy_type: 2
        )

        client_workspace_strategy.send(:save_location)
        expect(client_workspace_strategy.location_id).to be_present
      end
    end

    describe '#location=' do
      let(:new_location) { Cmdb::Location.new(name: Faker::Name.name) }

      context 'when setting a new location' do
        it 'assigns the location to the instance variable' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: {}, strategy_type: 2)
          client_workspace_strategy.location = new_location

          expect(client_workspace_strategy.location).to eq(new_location)
        end

        it 'sets workspace_id for new records' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: {}, strategy_type: 2)
          client_workspace_strategy.location = new_location

          expect(new_location[:workspace_id]).to eq(workspace.display_id)
        end
      end

      context 'when setting a persisted location' do
        it 'does not modify the workspace_id' do
          allow(workspace).to receive(:custom_form).and_return(@workspace_form)
          persisted_location = @location
          original_workspace_id = persisted_location.workspace_id

          client_workspace_strategy = ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: {}, strategy_type: 2)
          client_workspace_strategy.location = persisted_location

          expect(persisted_location.workspace_id).to eq(original_workspace_id)
        end
      end
    end

    describe '#meta_data=' do
      let(:workspace) { @account.workspaces.first.make_current }
      let(:workspace_strategy) { ClientWorkspaceStrategy.new(account_id: @account.id, workspace_id: workspace.display_id, meta_data: {}, strategy_type: 2) }
      let(:contact_data) do
        {
          'primary_contact' => {
            'first_name' => 'First name',
            'last_name' => 'S',
            'email' => 'name@freshworks.com',
            'phone' => '23542532'
          }
        }
      end
      let(:location_data) do
        {
          'location' => {
            'name' => 'Chennai4',
            'contact_name' => 'Contact name'
          }
        }
      end

      context 'when setting initial meta_data' do
        it 'sets contact data and marks as changed' do
          expect(workspace_strategy).to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = contact_data
          expect(workspace_strategy.meta_data).to eq(contact_data)
        end

        it 'sets location data and marks as changed' do
          expect(workspace_strategy).to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = location_data
          expect(workspace_strategy.meta_data).to eq(location_data)
        end
      end

      context 'when updating existing meta_data' do
        before { workspace_strategy.meta_data = contact_data }

        it 'merges location data with existing contact data' do
          expect(workspace_strategy).to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = location_data
          expect(workspace_strategy.meta_data).to eq(contact_data.merge(location_data))
        end

        it 'updates existing primary contact data' do
          updated_contact = {
            'primary_contact' => {
              'first_name' => 'Updated',
              'last_name' => 'Name'
            }
          }
          expect(workspace_strategy).to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = updated_contact
          expect(workspace_strategy.meta_data['primary_contact']).to eq(
                                                                       'first_name' => 'Updated',
                                                                       'last_name' => 'Name',
                                                                       'email' => 'name@freshworks.com',
                                                                       'phone' => '23542532'
                                                                     )
        end

        it 'does not mark as changed when data is identical' do
          expect(workspace_strategy).not_to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = contact_data
          expect(workspace_strategy.meta_data).to eq(contact_data)
        end
      end

      context 'when handling nested updates' do
        before do
          workspace_strategy.meta_data = contact_data.merge(location_data)
        end

        it 'partially updates primary_contact data' do
          expect(workspace_strategy).to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = {
            'primary_contact' => {
              'email' => 'updated@freshworks.com'
            }
          }
          expect(workspace_strategy.meta_data['primary_contact']).to eq(
                                                                       'first_name' => 'First name',
                                                                       'last_name' => 'S',
                                                                       'email' => 'updated@freshworks.com',
                                                                       'phone' => '23542532'
                                                                     )
        end

        it 'partially updates location data' do
          expect(workspace_strategy).to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = {
            'location' => {
              'contact_name' => 'Updated Contact'
            }
          }
          expect(workspace_strategy.meta_data['location']).to eq(
                                                                'name' => 'Chennai4',
                                                                'contact_name' => 'Updated Contact'
                                                              )
        end
      end

      context 'when handling nil values' do
        before do
          workspace_strategy.meta_data = contact_data.merge(location_data)
        end

        it 'ignores nil values in nested structures' do
          expect(workspace_strategy).not_to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = {
            'primary_contact' => {
              'first_name' => nil,
              'email' => nil
            },
            'location' => {
              'name' => nil
            }
          }
          expect(workspace_strategy.meta_data).to eq(contact_data.merge(location_data))
        end

        it 'preserves existing data when updating with partial nil values' do
          expect(workspace_strategy).to receive(:meta_data_will_change!)
          workspace_strategy.meta_data = {
            'primary_contact' => {
              'first_name' => 'NewName',
              'email' => nil
            },
            'location' => {
              'name' => nil,
              'contact_name' => 'New Contact'
            }
          }
          expect(workspace_strategy.meta_data['primary_contact']).to eq(
                                                                       'first_name' => 'NewName',
                                                                       'last_name' => 'S',
                                                                       'email' => 'name@freshworks.com',
                                                                       'phone' => '23542532'
                                                                     )
          expect(workspace_strategy.meta_data['location']).to eq(
                                                                'name' => 'Chennai4',
                                                                'contact_name' => 'New Contact'
                                                              )
        end
      end
    end
  end
end
