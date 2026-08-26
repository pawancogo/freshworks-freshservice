# frozen_string_literal: true

module Google::PeopleApi
  module ClientTestHelper
    include Google::PeopleApi::Constants

    def fetch_user_connections_response(number_of_contacts: 1, options: {})
      connections = []
      index = 0
      number_of_contacts.times do
        connections << user_object(options)
        index += 1
      end
      response = {
        connections: connections,
        nextSyncToken: options[:sync_token] || Faker::Lorem.characters(number: 100),
        totalItems: options[:total_items] || 1
      }
      response
    end

    def fetch_google_contact_objects(number_of_contacts = 1)
      contact_objects = []
      number_of_contacts.times do
        contact_objects << HashWithIndifferentAccess.new(user_object)
      end
      contact_objects
    end

    def user_object(options = {})
      response = {
        metadata: {
          deleted: options[:deleted] || false,
        },
        resourceName: options[:resource_name] || "people/c#{Faker::Number.number(digits: 18)}",
        etag: '%EgcBAgkuNz0+GgECIgxBUVM0REJYRUFxZz0=',
        names: [
          name_object({id: '737a5b68953c66e', displayName: 'Test contact', familyName: 'contact', givenName: 'Test', displayNameLastFirst: 'contact, Test', unstructuredName: 'Test contact'})
        ],
        emailAddresses: [
          email_address_object({id: '6ad21c40ba96bb4', user_email: options[:user_email] || Faker::Internet.email, primary: true, type: 'work', formattedType: 'Work'}),
          email_address_object({id: '6ad21c40ba96bb4', user_email: options[:user_email] || Faker::Internet.email})
        ],
        addresses: [ address_object({ primary: true }), address_object({ type: 'Home' }) ],
        phoneNumbers: [ phone_number_object({type: 'home'}), phone_number_object({type: 'work'}), phone_number_object({type: 'other'}), phone_number_object({type: 'mobile'}) ],
        organizations: [ organisation_object(options) ],
        memberships: [],
        biographies: [biographies_object]
      }
      response[:memberships] << membership_object if options[:memberships]
      response
    end

    def biographies_object
      {
        metadata: {
          primary: true,
          source: {
            type: 'CONTACT',
            id: '6ad21c40ba96bb4'
          }
        },
        value: Faker::Name.name,
        contentType: 'TEXT_PLAIN'
      }
    end

    def membership_object
      {
        metadata: {
          source: {
            type: 'CONTACT',
            id: '6ad21c40ba96bb4'
          }
        },
        contactGroupMembership: {
          contactGroupId: "#{Faker::Number.number(digits: 18)}",
          contactGroupResourceName: "contactGroups/#{Faker::Number.number(digits: 18)}"
        }
      }
    end

    def organisation_object(options = {})
      {
        metadata: {
          primary: true,
          source: {
            type: 'CONTACT',
            id: '6ad21c40ba96bb4'
          }
        },
        name: Faker::Company.name,
        title: 'Captain'
      }
    end

    def phone_number_object(options = {})
      number = {
        metadata: {
          source: {
            type: 'CONTACT',
            id: '6ad21c40ba96bb4'
          }
        },
        value: '+1 7199 43002',
        type: options[:type] || 'mobile',
        formattedType: 'Mobile'
      }
      number[:metadata][:primary] = true if options[:primary]
      number
    end

    def address_object(options = {})
      address = {
        metadata: {
          source: {
            type: 'CONTACT',
            id: '6ad21c40ba96bb4'
          }
        },
        formattedValue: '2 FL-7\n33128\nEstate Road, Miami, FL 33128\nUS',
        type: options[:type] || 'work',
        formattedType: 'Work',
        poBox: '33128',
        streetAddress: '2 FL-7',
        extendedAddress: 'Estate Road',
        city: 'Miami',
        region: 'FL',
        postalCode: '33128',
        country: 'US',
        countryCode: 'US'
      }
      address[:metadata][:primary] = true if options[:primary]
      address
    end

    def email_address_object(options = {})
      email_address = {
        metadata: {
          source: {
            type: 'CONTACT',
            id: options[:id] || '6ad21c40ba96bb4'
          }
        },
        value: options[:user_email] || Faker::Internet.email,
        type: options[:type] || 'home',
        formattedType: options[:formattedType] || 'Home'
      }
      email_address[:metadata][:primary] = true if options[:primary]
      email_address
    end

    def name_object(options = {})
      {
        metadata: {
          primary: true,
          source: {
            type: 'CONTACT',
            id: options[:id] || '61ff4d6b88e75e64'
          }
        },
        displayName: options[:displayName] || 'Freshservice Test',
        familyName: options[:familyName] || 'Test',
        givenName: options[:givenName] || 'Freshservice',
        displayNameLastFirst: options[:displayNameLastFirst] || 'Test, Freshservice',
        unstructuredName: options[:unstructuredName] || 'Freshservice Test'
      }
    end

    def fetch_user_connections_with_created_people_response(options = {})
      fetch_user_connections_response(options: options).merge!(
          fetch_batch_create_contact_response(options[:contact_name1] || Faker::Name.name, options[:contact_name2] || Faker::Name.name)
        )
    end

    def fetch_batch_create_contact_response(contact_name1, contact_name2)
      {
        createdPeople: [
          {
            httpStatusCode: 200,
            person: {
              resourceName: 'people/c4079122990981584055',
              etag: '%EgUBAi43PRoBAiIMNHB6NXlwb0VzL289',
              names: [
                name_object({id: '389bf4bf889614b7', displayName: contact_name1, givenName: contact_name1, displayNameLastFirst: contact_name1, unstructuredName: contact_name1})
              ]
            },
            requestedResourceName: 'people/c4079122990981584055',
            status: {}
          },
          {
            httpStatusCode: 200,
            person: {
              resourceName: 'people/c6523130854710193471',
              etag: '%EgUBAi43PRoBAiIMNHB6NXlwb0VzL289',
              names: [
                name_object({id: '5a86d0f38a642d3f', displayName: contact_name2, givenName: contact_name2, displayNameLastFirst: contact_name2, unstructuredName: contact_name2})
              ]
            },
            requestedResourceName: 'people/c6523130854710193471',
            status: {}
          }
        ]
      }
    end

    def fetch_create_contact_group_response
      {
        resourceName: 'contactGroups/32f04bec88858984',
        etag: 'wd4HGCQFjIM=',
        metadata: {
          updateTime: '2022-02-14T17:32:41.574574Z'
        },
        groupType: 'USER_CONTACT_GROUP',
        name: 'Freshworks contacts',
        formattedName: 'test_cg'
      }
    end

    def fetch_update_contact_response(options = {})
      {
        resourceName: options[:resource_name] || 'contactGroups/32f04bec88858984',
        etag: options[:etag] || 'wd4HGCQFjIM=',
      }
    end

    def fetch_contact_groups
      {
        contactGroups: [
          {
            resourceName: 'contactGroups/5029ace80e14bf59',
            etag: 'nfxtHSByh/k=',
            metadata: {
              updateTime: '2022-02-03T07:44:30.400914Z'
            },
            groupType: 'USER_CONTACT_GROUP',
            name: 'Freshworks contacts',
            formattedName: 'Freshworks contacts',
            memberCount: 15
          }
        ],
        totalItems: 1,
        nextSyncToken: 'EOLfi5qt__UC'
      }
    end

    def fetch_batch_update_contact_response_body(options = {})
      contact_name = options[:contact_name] || Faker::Name.name
      {
        updateResult: {
          'people/c5870022073114768087': {
            httpStatusCode: 200,
            person: {
              resourceName: options[:resource_name] || 'people/c5870022073114768087',
              etag: options[:etag] || '%EgUBAi43PRoBAiIMMndWdEtWRUZZbk09',
              names: [
                {
                  metadata: {
                    primary: true,
                    source: {
                      type: 'CONTACT',
                      id: '61ff4d6b88e75e64'
                    }
                  },
                  displayName: contact_name,
                  givenName: contact_name,
                  displayNameLastFirst: contact_name,
                  unstructuredName: contact_name
                }
              ]
            },
            requestedResourceName: 'people/c5870022073114768087',
            status: {}
          }
        }
      }
    end
  end
end
