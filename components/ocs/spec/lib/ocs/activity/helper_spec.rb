# frozen_string_literal: true

require_relative '../../../spec_helper'

# Create a test class that includes the helper module
class TestHelperClass
  include Ocs::Activity::Helper
end

RSpec.describe Ocs::Activity::Helper, type: :module do
  let(:helper) { TestHelperClass.new }

  before do
    # Mock TelephoneNumber to control validation behavior
    stub_const('TelephoneNumber', Class.new do
      def self.valid?(number)
        return false if number.blank?
        # Simple validation: must start with + and have 10-15 digits
        /^\+\d{10,15}$/.match?(number.to_s)
      end
    end)
  end

  describe '#get_agent_number_for_channel' do
    let(:activity_associations) do
      {
        notifier: {
          mobile: '+1234567890',
          phone: '+9876543210',
          preferences: {
            phone_contact: '+1111111111',
            sms_contact: '+2222222222',
            whatsapp_contact: '+3333333333'
          }
        }
      }
    end

    context 'when contact_type exists' do
      it 'should call masked_contact when contact_type is found for SMS channel' do
        # SMS channel (1) maps to :sms_contact
        channel = 1  # SMS channel
        key = :notifier

        result = helper.get_agent_number_for_channel(activity_associations, key, channel)

        # Should call masked_contact with :sms_contact when contact_type exists
        # Should call masked_contact with :sms_contact and return masked number
        expect(result).to eq('********222')  # masked version of +2222222222
      end

      it 'should call masked_contact when contact_type is found for WhatsApp channel' do
        # WhatsApp channel (7) maps to :whatsapp_contact
        channel = 7  # WhatsApp channel
        key = :notifier

        result = helper.get_agent_number_for_channel(activity_associations, key, channel)

        # Should call masked_contact with :whatsapp_contact when contact_type exists
        # Should call masked_contact with :whatsapp_contact and return masked number
        expect(result).to eq('********333')  # masked version of +3333333333
      end

      it 'should call masked_contact when contact_type is found for Phone channel' do
        # Phone channel (0) maps to :phone_contact
        channel = 0  # Phone channel
        key = :notifier

        result = helper.get_agent_number_for_channel(activity_associations, key, channel)

        # Should call masked_contact with :phone_contact when contact_type exists
        # Should call masked_contact with :phone_contact and return masked number
        expect(result).to eq('********111')  # masked version of +1111111111
      end
    end

    context 'when contact_type does not exist' do
      it 'should not call masked_contact when contact_type is nil' do
        # Use a channel that doesn't map to any contact type
        channel = 99  # Unknown channel maps to nil contact_type
        key = :notifier

        result = helper.get_agent_number_for_channel(activity_associations, key, channel)

        # Since contact_type is nil, masked_contact should NOT be called
        # Since contact_type is nil, masked_contact should NOT be called, condition is false
        # Since agent_number is nil and preferences ARE present, get_agent_number should NOT be called
        expect(result).to be_nil
      end
    end

    context 'when agent_number is already present' do
      it 'should not call get_agent_number when agent_number is already present' do
        # Mock masked_contact to return a value (simulating successful masked_contact call)
        allow(helper).to receive(:masked_contact).and_return('+1234567890')

        channel = 1  # SMS channel
        key = :notifier

        # Mock get_agent_number to track if it gets called
        expect(helper).not_to receive(:get_agent_number)

        result = helper.get_agent_number_for_channel(activity_associations, key, channel)

        # get_agent_number fallback should not be called when agent_number is already present
        # Since agent_number.present? is true, the unless condition is false, get_agent_number should NOT be called
        expect(result).to eq('+1234567890')
      end
    end

    context 'when masked_contact returns nil and no preferences' do
      let(:activity_associations_no_preferences) do
        {
          notifier: {
            mobile: '+1234567890',
            phone: '+9876543210'
            # No :preferences key
          }
        }
      end

      it 'should call get_agent_number as fallback when no preferences' do
        # Use a channel that doesn't map to any contact type and no preferences
        channel = 99  # Unknown channel
        key = :notifier

        result = helper.get_agent_number_for_channel(activity_associations_no_preferences, key, channel)

        # get_agent_number fallback should be called when no contact_type and no preferences
        # Since contact_type is nil AND preferences don't exist, get_agent_number should be called
        expect(result).to eq('********890')  # masked version of mobile number
      end

      it 'should not call get_agent_number when masked_contact returns nil but preferences exist' do
        activity_associations_invalid_preference = {
          notifier: {
            mobile: '+1234567890',
            phone: '+9876543210',
            preferences: {
              phone_contact: nil  # Invalid format
            }
          }
        }

        channel = 0  # Phone channel maps to :phone_contact
        key = :notifier

        result = helper.get_agent_number_for_channel(activity_associations_invalid_preference, key, channel)

        # masked_contact is called but returns nil due to invalid number
        # Since agent_number is NOT present but preferences ARE present, get_agent_number should NOT be called
        # Condition: unless nil.present? || true  =>  unless false || true  =>  unless true  =>  false (don't execute)
        expect(result).to be_nil
      end

      it 'should call get_agent_number when both agent_number and preferences are absent' do
        activity_associations_minimal = {
          notifier: {
            mobile: '+1234567890',
            phone: '+9876543210'
            # No :preferences at all
          }
        }

        channel = 99  # Unknown channel (contact_type will be nil)
        key = :notifier

        result = helper.get_agent_number_for_channel(activity_associations_minimal, key, channel)

        # contact_type is nil, so masked_contact is NOT called, agent_number remains nil
        # get_agent_number fallback condition: unless nil.present? || nil.present?  =>  unless false || false  =>  unless false  =>  true (execute)
        # Both conditions for the unless are false, so get_agent_number SHOULD be called
        expect(result).to eq('********890')  # Should return masked mobile number
      end
    end
  end

  describe '#masked_contact' do
    let(:activity_associations) do
      {
        notifier: {
          preferences: {
            phone_contact: '+1234567890',
            invalid_contact: 'invalid_number',
            empty_contact: '',
            nil_contact: nil
          }
        }
      }
    end

    context 'when value is present and valid' do
      it 'should call mask_number for valid phone number' do
        key = :notifier
        contact_field = :phone_contact

        result = helper.send(:masked_contact, activity_associations, key, contact_field)

        # mask_number should be called when value is present and valid
        # Both conditions are true, so mask_number should be called
        expect(result).to eq('********890')  # masked version of +1234567890
      end
    end

    context 'when value is present but invalid' do
      it 'should return for invalid phone number' do
        key = :notifier
        contact_field = :invalid_contact

        result = helper.send(:masked_contact, activity_associations, key, contact_field)

        # mask_number should be called when value is present, even if invalid
        # value.present? is true but valid_number?(value) is false, so mask_number still gets called for invalid numbers
        expect(result).to eq("***********ber")
      end
    end

    context 'when value is not present' do
      it 'should return nil for empty string' do
        key = :notifier
        contact_field = :empty_contact

        result = helper.send(:masked_contact, activity_associations, key, contact_field)

        # mask_number should not be called when value is empty string
        # value.present? is false, so condition fails
        expect(result).to be_nil
      end

      it 'should return nil for nil value' do
        key = :notifier
        contact_field = :nil_contact

        result = helper.send(:masked_contact, activity_associations, key, contact_field)

        # mask_number should not be called when value is nil
        # value.present? is false, so condition fails
        expect(result).to be_nil
      end

      it 'should return nil for non-existent contact field' do
        key = :notifier
        contact_field = :non_existent_field

        result = helper.send(:masked_contact, activity_associations, key, contact_field)

        # mask_number should not be called when contact field doesn't exist
        # value is nil, so value.present() is false, condition fails
        expect(result).to be_nil
      end
    end
  end

  describe 'integration test for complete flow' do
    it 'should demonstrate complete flow integration' do
      # Scenario 1: masked_contact called with valid preference number
      activity_associations_with_valid_pref = {
        agent: {
          mobile: '+9999999999',
          preferences: {
            sms_contact: '+1111111111'  # Valid number in preferences
          }
        }
      }

      result = helper.get_agent_number_for_channel(activity_associations_with_valid_pref, :agent, 1)
      expect(result).to eq('********111')

      # Scenario 2: masked_contact called but returns nil, get_agent_number not called due to preferences
      activity_associations_with_invalid_pref = {
        agent: {
          mobile: '+9999999999',
          preferences: {
            sms_contact: nil  # Invalid number in preferences
          }
        }
      }

      result = helper.get_agent_number_for_channel(activity_associations_with_invalid_pref, :agent, 1)
      expect(result).to be_nil  # masked_contact returns nil, get_agent_number not called

      # Scenario 3: no contact_type, no preferences, fallback to get_agent_number
      activity_associations_no_prefs = {
        agent: {
          mobile: '+9999999999'
          # No preferences
        }
      }

      result = helper.get_agent_number_for_channel(activity_associations_no_prefs, :agent, 99)
      expect(result).to eq('********999')  # get_agent_number executed as fallback
    end
  end

  describe '#mask_number' do
    context 'when number length is 3 or less' do
      it 'should return number as-is for single digit' do
        result = helper.mask_number('1')
        expect(result).to eq('1')
      end

      it 'should return number as-is for 2 digits' do
        result = helper.mask_number('12')
        expect(result).to eq('12')
      end

      it 'should return number as-is for exactly 3 digits' do
        result = helper.mask_number('123')
        expect(result).to eq('123')
      end

      it 'should return number as-is for empty string' do
        result = helper.mask_number('')
        expect(result).to eq('')
      end
    end

    context 'when number length is greater than 3' do
      it 'should mask number with 4 digits' do
        result = helper.mask_number('1234')
        expect(result).to eq('*234')
      end

      it 'should mask number with 7 digits' do
        result = helper.mask_number('2342233')
        expect(result).to eq('****233')
      end

      it 'should mask number with 11 digits (phone number)' do
        result = helper.mask_number('+1234567890')
        expect(result).to eq('********890')
      end
    end
  end

  # Additional specific coverage tests to ensure exact functionality coverage
  describe 'masked_contact conditional execution' do
    context 'when contact_type exists for channel' do
      it 'should call masked_contact when contact_type is found' do
        # Ensure CHANNEL_CONTACT_TYPES[1] returns :sms_contact (truthy)
        activity_associations = {
          notifier: {
            preferences: {
              sms_contact: '+1234567890'
            }
          }
        }

        # This should trigger the masked_contact call when contact_type exists
        result = helper.get_agent_number_for_channel(activity_associations, :notifier, 1)
        expect(result).to eq('********890')  # This proves masked_contact was called
      end

      it 'should NOT call masked_contact when contact_type does not exist' do
        activity_associations = {
          notifier: {
            mobile: '+1234567890',
            preferences: {
              some_key: 'some_value'  # Non-empty preferences to prevent get_agent_number fallback
            }
          }
        }

        # Channel 999 should return nil contact_type, so masked_contact should be skipped
        # get_agent_number should also be skipped due to preferences being present
        result = helper.get_agent_number_for_channel(activity_associations, :notifier, 999)
        expect(result).to be_nil  # This proves masked_contact was NOT called and get_agent_number was also skipped
      end
    end

    context 'get_agent_number fallback execution' do
      it 'should call get_agent_number when no contact_type and no preferences' do
        activity_associations = {
          notifier: {
            mobile: '+1234567890'
            # No preferences key at all
          }
        }

        # Channel 999 returns nil contact_type, so masked_contact won't be called
        # agent_number will be nil (not present) AND preferences are not present
        # So get_agent_number fallback should be triggered
        result = helper.get_agent_number_for_channel(activity_associations, :notifier, 999)
        expect(result).to eq('********890')  # This proves get_agent_number was called as fallback
      end

      it 'should NOT call get_agent_number when agent_number is already present' do
        activity_associations = {
          notifier: {
            mobile: '+1234567890',
            preferences: {
              sms_contact: '+9876543210'
            }
          }
        }

        # masked_contact will be called and return a value for agent_number
        # So get_agent_number fallback should not be triggered since agent_number is present
        result = helper.get_agent_number_for_channel(activity_associations, :notifier, 1)
        expect(result).to eq('********210')  # This proves get_agent_number was NOT called (result from masked_contact)
      end
    end

    context 'masked_contact internal logic' do
      it 'should call mask_number when value is present and valid' do
        activity_associations = {
          notifier: {
            preferences: {
              phone_contact: '+1234567890'  # Valid and present
            }
          }
        }

        result = helper.send(:masked_contact, activity_associations, :notifier, :phone_contact)
        expect(result).to eq('********890')
      end

      it 'should NOT call mask_number when value is not present' do
        activity_associations = {
          notifier: {
            preferences: {
              phone_contact: nil  # Not present
            }
          }
        }

        result = helper.send(:masked_contact, activity_associations, :notifier, :phone_contact)
        expect(result).to be_nil  # This proves mask_number was NOT called
      end
    end
  end
end
